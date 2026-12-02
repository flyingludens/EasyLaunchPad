import Foundation

/// 判断本次启动是否由「登录时自动启动」触发。
///
/// 为什么不能看用户偏好：`settings.autoStart` 只是用户在设置里勾选的值，
/// 与本次进程如何被拉起无关。用它判断会出现「用户开过一次登录自启后，
/// 之后每次手动启动都不弹启动器」的 bug——因为 autoStart 一直是 true。
///
/// 这里改用真实的登录时间：登录项启动必然发生在用户登录后的很短时间窗口内。
/// 用户登录后隔一段时间手动启动，间隔远大于阈值，判为手动启动。
enum LaunchOrigin {
    /// 登录后多久内启动算作登录项启动。
    /// 放宽到 120 秒是为了覆盖登录后系统较慢、多个登录项排队启动的情况。
    static let loginItemWindow: TimeInterval = 120

    /// 本次启动是否来自登录项。
    static func isLoginItemLaunch(
        now: Date = Date(),
        loginTime: Date? = consoleUserLoginTime(),
        window: TimeInterval = loginItemWindow
    ) -> Bool {
        guard let loginTime else { return false }
        let delta = now.timeIntervalSince(loginTime)
        // 时间倒挂（时钟被调整）时判为手动启动，宁可多弹一次全屏
        guard delta >= 0 else { return false }
        return delta <= window
    }

    /// 当前控制台用户的登录时间；读不到时返回 nil。
    static func consoleUserLoginTime() -> Date? {
        var entry = utmpx()
        setutxent()
        defer { endutxent() }
        let me = NSUserName()
        while let record = getutxent() {
            guard record.pointee.ut_type == USER_PROCESS else { continue }
            let name = withUnsafeBytes(of: record.pointee.ut_user) { raw in
                String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
            }
            guard name == me else { continue }
            let tv = record.pointee.ut_tv
            _ = entry
            return Date(timeIntervalSince1970: TimeInterval(tv.tv_sec))
        }
        return nil
    }
}
