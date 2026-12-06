import Foundation

/// 运行环境判定。测试宿主会真的启动本 App，目录扫描、图标预热、全屏窗口
/// 都会参与进来，必须有一处统一判据，避免每个入口各写一份。
enum AppEnvironment {
    static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
}
