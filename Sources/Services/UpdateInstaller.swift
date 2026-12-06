import AppKit
import CryptoKit
import Foundation

/// 下载、校验并安装更新（PKG 展开 → 安全替换 → 重启）。
///
/// 安装包用 PKG 而不是 DMG：PKG 已经是唯一发布格式，应用内更新读同一份资产，
/// 不会再出现「Release 里没有 DMG，检查更新直接失败」。
/// 展开走 `pkgutil --expand-full`，不执行包里的安装脚本——替换由本类完成，
/// 不需要 root 权限，也不会弹管理员授权框。
@MainActor
final class UpdateInstaller {
    static let shared = UpdateInstaller()

    private let fileManager = FileManager.default

    /// 应用是否位于可写位置（自动更新要求安装在 /Applications 等可写目录）。
    var isUpdatable: Bool {
        let bundleURL = Bundle.main.bundleURL
        return fileManager.isWritableFile(atPath: bundleURL.deletingLastPathComponent().path)
    }

    /// 流式下载 PKG（实时进度回调），校验 SHA-256 后返回本地文件路径。
    func download(_ release: ReleaseInfo, progressHandler: @escaping @Sendable (Double) -> Void) async throws -> URL {
        let delegate = ProgressDownloadDelegate(progressHandler: progressHandler)
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        let (tempURL, response): (URL, URLResponse) = try await withCheckedThrowingContinuation { continuation in
            delegate.continuation = continuation
            session.downloadTask(with: URLRequest(url: release.packageURL)).resume()
        }
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw UpdateError.network((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        let data = try Data(contentsOf: tempURL)
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        guard digest.lowercased() == release.sha256.lowercased() else {
            throw UpdateError.checksumMismatch
        }
        let destination = fileManager.temporaryDirectory
            .appendingPathComponent("EasyLaunchPad-\(release.version).pkg")
        try? fileManager.removeItem(at: destination)
        try fileManager.moveItem(at: tempURL, to: destination)
        return destination
    }

    /// 展开 PKG、取出其中的应用、安全替换当前应用，返回是否成功。
    @discardableResult
    func install(from packageURL: URL) throws -> Bool {
        let target = Bundle.main.bundleURL

        let base = fileManager.temporaryDirectory
            .appendingPathComponent("EasyLaunchPad-update-\(UUID().uuidString)")
        let expanded = base.appendingPathComponent("expanded")
        let staging = base.appendingPathComponent("EasyLaunchPad.app")
        try fileManager.createDirectory(at: base, withIntermediateDirectories: true)

        defer { try? fileManager.removeItem(at: base) }

        // 展开安装包（不执行 Scripts：preinstall/postinstall 是给 Installer 用的，
        // 这里自己完成替换，避免把 root 权限引入应用内更新）
        let expand = Process()
        expand.executableURL = URL(fileURLWithPath: "/usr/sbin/pkgutil")
        expand.arguments = ["--expand-full", packageURL.path, expanded.path]
        try expand.run()
        expand.waitUntilExit()
        guard expand.terminationStatus == 0 else { throw UpdateError.expandFailed }

        // 取出应用放到暂存目录
        let payloadApp = expanded.appendingPathComponent("Payload/EasyLaunchPad.app")
        guard fileManager.fileExists(atPath: payloadApp.path) else { throw UpdateError.appNotFound }
        try fileManager.copyItem(at: payloadApp, to: staging)

        // 安全替换：唯一化备份名（避免与历史遗留目录冲突）→ 新包就位 → 清理；失败则回滚
        let backup = target.deletingLastPathComponent()
            .appendingPathComponent("EasyLaunchPad.app.old-\(UUID().uuidString)")
        try fileManager.moveItem(at: target, to: backup)
        do {
            try fileManager.moveItem(at: staging, to: target)
        } catch {
            // 回滚：先清掉可能已部分就位的 target，再把备份移回原位。
            // 顺序不能颠倒——先删备份再移动会让备份凭空消失，旧包无法恢复。
            try? fileManager.removeItem(at: target)
            try? fileManager.moveItem(at: backup, to: target)
            throw UpdateError.installFailed(error.localizedDescription)
        }
        // 新包可能带着隔离属性。带着它启动会被 Gatekeeper 拦下
        // （「已损坏」/「无法验证」），所以替换成功后立刻清掉。
        QuarantineService.strip(from: target)
        try? fileManager.removeItem(at: backup)
        cleanupLegacyBackups(at: target.deletingLastPathComponent())
        return true
    }

    /// 尽力清理历史版本的固定名备份目录（权限不足时静默跳过）。
    private func cleanupLegacyBackups(at directory: URL) {
        let legacyNames = [
            "EasyLaunchPad.app.old",
            "EasyLaunchPad.app.bak",
        ]
        for name in legacyNames {
            try? fileManager.removeItem(at: directory.appendingPathComponent(name))
        }
        if let contents = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey]
        ) {
            for url in contents where url.lastPathComponent.hasPrefix("EasyLaunchPad.app.bak-") {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    /// 退出当前进程并重新启动新版本。
    /// 不经过 shell：应用路径可能含空格、引号或 `$()`，拼进 `sh -c` 会被当成命令执行。
    func relaunch() {
        let appURL = Bundle.main.bundleURL
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/bin/sh")
        // 用位置参数把路径交给 open，路径内容不参与脚本解析。
        task.arguments = ["-c", "sleep 1; open \"$1\"", "elp-relaunch", appURL.path]
        try? task.run()
        NSApp.terminate(nil)
    }

}

/// URLSession 下载委托：转发实时进度，桥接 async/await 结果。
private final class ProgressDownloadDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let progressHandler: @Sendable (Double) -> Void
    var continuation: CheckedContinuation<(URL, URLResponse), Error>?
    private var downloadedURL: URL?

    init(progressHandler: @escaping @Sendable (Double) -> Void) {
        self.progressHandler = progressHandler
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        let destination = FileManager.default.temporaryDirectory
            .appendingPathComponent("EasyLaunchPad-download-\(UUID().uuidString).pkg")
        try? FileManager.default.removeItem(at: destination)
        try? FileManager.default.moveItem(at: location, to: destination)
        downloadedURL = destination
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        progressHandler(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        if let error {
            continuation?.resume(throwing: error)
            continuation = nil
        } else if let downloadedURL, let response = task.response {
            continuation?.resume(returning: (downloadedURL, response))
            continuation = nil
        } else {
            continuation?.resume(throwing: UpdateError.installFailed("下载未产生文件"))
            continuation = nil
        }
    }
}
