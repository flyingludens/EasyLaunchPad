import Foundation
import XCTest
@testable import EasyLaunchPad

/// 启动来源判断的回归测试。
///
/// 对应缺陷：AppDelegate 用 `settings.autoStart`（用户偏好）判断本次是否登录自启。
/// 用户一旦勾过「登录时自动启动」，之后每次手动启动都会被当成登录自启，
/// 全屏启动器永远不弹出来。
final class LaunchOriginTests: XCTestCase {

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testJustAfterLoginIsLoginItem() {
        let login = now.addingTimeInterval(-5)
        XCTAssertTrue(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: login, window: 120),
            "登录后 5 秒启动，属于登录项"
        )
    }

    func testAtWindowBoundaryIsLoginItem() {
        let login = now.addingTimeInterval(-120)
        XCTAssertTrue(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: login, window: 120),
            "恰好等于窗口边界应算登录项"
        )
    }

    func testBeyondWindowIsManualLaunch() {
        let login = now.addingTimeInterval(-121)
        XCTAssertFalse(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: login, window: 120),
            "超过窗口就是用户手动启动"
        )
    }

    /// 核心场景：用户登录几小时后手动点图标。
    func testHoursAfterLoginIsManualLaunch() {
        let login = now.addingTimeInterval(-3 * 3600)
        XCTAssertFalse(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: login, window: 120),
            "登录 3 小时后手动启动，必须弹启动器"
        )
    }

    /// 读不到登录时间时判为手动启动：宁可多弹一次，也不要静默不弹。
    func testMissingLoginTimeIsManualLaunch() {
        XCTAssertFalse(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: nil, window: 120),
            "无法判断来源时应弹启动器"
        )
    }

    /// 时钟被调整导致登录时间晚于当前时间时，判为手动启动。
    func testFutureLoginTimeIsManualLaunch() {
        let login = now.addingTimeInterval(3600)
        XCTAssertFalse(
            LaunchOrigin.isLoginItemLaunch(now: now, loginTime: login, window: 120),
            "时间倒挂时不应判为登录项"
        )
    }

    /// 真实环境能读到登录时间（本机已登录）。
    func testConsoleUserLoginTimeIsAvailable() {
        let loginTime = LaunchOrigin.consoleUserLoginTime()
        XCTAssertNotNil(loginTime, "应能从 utmpx 读到当前用户登录时间")
        if let loginTime {
            XCTAssertLessThanOrEqual(loginTime, Date(), "登录时间不应晚于当前时间")
        }
    }
}
