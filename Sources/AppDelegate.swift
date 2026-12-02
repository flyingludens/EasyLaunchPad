import AppKit
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // 测试宿主会以本 App 作为 host 启动，此时不应弹全屏启动器、
        // 也不应改写自身包的扩展属性——否则测试会被真实 UI 与文件操作拖住。
        if Self.isRunningTests {
            return
        }
        // 应用能被启动说明 Gatekeeper 已放行一次；此时把包上的隔离属性清掉，
        // 否则自动更新替换后的新包会再次被拦（表现为「已损坏」）。
        QuarantineService.strip(from: Bundle.main.bundleURL)
        let state = AppState.shared
        let content = MenuBarMenuView()
            .environmentObject(state)
            .environmentObject(state.controller)
            .environmentObject(state.updateManager)
            .environmentObject(StatusBarPanelController.shared)
        StatusBarPanelController.shared.install(content: NSHostingView(rootView: content))
        // 登录项启动时不弹全屏（会打断用户开机后的操作）；手动启动直接呼出启动器。
        // 判据是真实登录时间，不是 autoStart 偏好——后者只表示用户勾过这个开关，
        // 用它判断会导致「开过一次登录自启后，手动启动再也不弹启动器」。
        if !LaunchOrigin.isLoginItemLaunch() {
            DispatchQueue.main.async {
                state.controller.show()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // show() 内部会 guard 已可见的情况，这里按可见性切换，
        // 否则启动器已显示时点 Dock 图标毫无反应。
        let controller = AppState.shared.controller
        if controller.isVisible {
            controller.hide()
        } else {
            controller.show()
        }
        return false
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // 启动器窗口隐藏后 App 需驻留菜单栏，绝不随窗口关闭而退出
        false
    }

    /// 当前进程是否作为 XCTest 宿主运行。
    /// 单元测试以本 App 为 host，若不区分，测试期间会真的创建全屏窗口、
    /// 抢焦点并改写自身包属性，导致测试挂起。
    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
}
