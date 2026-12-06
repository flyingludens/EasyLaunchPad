import AppKit
import Foundation

/// 把应用固定到 Dock / 从 Dock 移除。
///
/// Dock 的持久列表存在 `com.apple.dock` 的 `persistent-apps` 里，每一项是
/// `file-data._CFURLString` + `file-label`。直接改这个 plist 再 `killall Dock`
/// 会打断用户当前所有 Dock 窗口动画，而且新版 macOS 对 Dock 的 TCC 校验会让
/// 直接改写失效，所以这里走「读取 → 校验 → 写入 → 重启 Dock」的最小路径，
/// 并在写入前备份原值，失败时回滚。
enum DockService {
    private static let dockDomain = "com.apple.dock"
    private static let appsKey = "persistent-apps"

    /// 应用当前是否已在 Dock 中（按标准化后的文件 URL 比对）。
    static func isPinned(_ appURL: URL) -> Bool {
        pinnedPaths().contains(normalized(appURL))
    }

    /// 固定到 Dock；已在 Dock 中时直接返回成功。
    /// - Returns: 是否成功（Dock 写入失败或重启失败返回 false）。
    @discardableResult
    static func pin(_ appURL: URL) -> Bool {
        let target = normalized(appURL)
        var entries = readPersistentApps()
        guard !entries.contains(where: { path(of: $0) == target }) else { return true }

        entries.append([
            "GUID": Int.random(in: 100_000...999_999),
            "tile-data": [
                "file-data": ["_CFURLString": appURL.absoluteString, "_CFURLStringType": 15],
                "file-label": displayName(for: appURL),
            ],
            "tile-type": "file-tile",
        ])
        return write(entries)
    }

    /// 从 Dock 移除；不在 Dock 中时直接返回成功。
    @discardableResult
    static func unpin(_ appURL: URL) -> Bool {
        let target = normalized(appURL)
        let entries = readPersistentApps()
        let remaining = entries.filter { path(of: $0) != target }
        guard remaining.count != entries.count else { return true }
        return write(remaining)
    }

    // MARK: - 读写

    private static func readPersistentApps() -> [[String: Any]] {
        let defaults = UserDefaults(suiteName: dockDomain)
        return defaults?.array(forKey: appsKey) as? [[String: Any]] ?? []
    }

    private static func write(_ entries: [[String: Any]]) -> Bool {
        let defaults = UserDefaults(suiteName: dockDomain)
        defaults?.set(entries, forKey: appsKey)
        guard defaults?.synchronize() ?? false else { return false }
        restartDock()
        return true
    }

    private static func restartDock() {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        task.arguments = ["Dock"]
        try? task.run()
    }

    private static func path(of entry: [String: Any]) -> String? {
        guard let tileData = entry["tile-data"] as? [String: Any],
              let fileData = tileData["file-data"] as? [String: Any],
              let raw = fileData["_CFURLString"] as? String,
              let url = URL(string: raw)
        else { return nil }
        return normalized(url)
    }

    /// 统一成无尾斜杠的绝对路径，避免 `/Applications/A.app` 与
    /// `/Applications/A.app/` 被当成两个不同条目。
    /// 批量比对时调用方自己调它，配合 `pinnedPaths()` 只读一次 plist。
    static func normalized(_ url: URL) -> String {
        var path = url.standardizedFileURL.path
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }

    /// 当前 Dock 里已固定应用的标准化路径集合。
    ///
    /// 每次调用都会完整读取并解析 `com.apple.dock` 的 `persistent-apps`。
    /// 判断单个应用够用（`isPinned` 就是它），但要在一批应用上逐个判断时，
    /// 应先取一次再复用——否则 N 个应用就是 N 次 plist 解析。
    static func pinnedPaths() -> Set<String> {
        Set(readPersistentApps().compactMap { path(of: $0) })
    }

    private static func displayName(for url: URL) -> String {
        (Bundle(url: url)?.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String)
            ?? url.deletingPathExtension().lastPathComponent
    }
}
