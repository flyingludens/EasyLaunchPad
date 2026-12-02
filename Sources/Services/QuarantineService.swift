import Foundation

/// 隔离属性（com.apple.quarantine）处理。
///
/// 背景：本应用用 ad-hoc 签名（无 Apple 开发者账号）。macOS 的 Gatekeeper 对
/// 「带隔离属性 + 非 Developer ID 签名」的应用一律拒绝，提示
/// 「无法验证…是否包含恶意软件」；签名再被改动过则提示「已损坏」。
/// 这两条提示与代码无关，只取决于隔离属性在不在。
///
/// 浏览器下载的 DMG、以及从 DMG 里拖出来的 .app 都会带上隔离属性，
/// 所以「通过 DMG 双击安装」这条路在没有开发者账号时必然被拦。
/// 本类负责在应用能运行之后，把自身包上的隔离属性清掉，
/// 让后续启动与自动更新不再被拦。
enum QuarantineService {
    private static let attribute = "com.apple.quarantine"

    /// 递归清除指定包的隔离属性。
    /// - Returns: 清除后包上是否已无隔离属性。
    @discardableResult
    static func strip(from url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path) else { return false }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/xattr")
        task.arguments = ["-dr", attribute, url.path]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        do {
            try task.run()
        } catch {
            return false
        }
        task.waitUntilExit()
        return !hasQuarantine(url)
    }

    /// 指定路径（含包内文件）是否带隔离属性。
    static func hasQuarantine(_ url: URL) -> Bool {
        guard let values = try? url.extendedAttribute(named: attribute) else { return false }
        return !values.isEmpty
    }

    /// 当前运行的应用是否仍带隔离属性。
    static var appBundleIsQuarantined: Bool {
        hasQuarantine(Bundle.main.bundleURL)
    }
}

private extension URL {
    /// 读取扩展属性原始值；属性不存在时返回 nil。
    func extendedAttribute(named name: String) throws -> Data? {
        let path = self.path
        let length = getxattr(path, name, nil, 0, 0, XATTR_NOFOLLOW)
        guard length > 0 else { return nil }
        var buffer = [UInt8](repeating: 0, count: length)
        let read = getxattr(path, name, &buffer, length, 0, XATTR_NOFOLLOW)
        guard read > 0 else { return nil }
        return Data(buffer.prefix(read))
    }
}
