import AppKit
import Carbon.HIToolbox
import Combine

@MainActor
final class AppState: ObservableObject {
    /// 全局单例：菜单栏、设置、热键与 Dock 图标入口共享同一实例，
    /// 避免多个 AppState 各自持有设置快照导致改动不生效。
    static let shared = AppState()

    let controller = EasyLaunchPadController()
    let catalog = AppCatalog()
    let settings = EasyLaunchPadSettings()
    lazy var updateManager = UpdateManager()
    private var shortcuts: ShortcutManager?
    private var cancellables: Set<AnyCancellable> = []
    /// 快捷键录制中：此期间不重新注册全局热键。
    private var isHotkeyPaused = false

    init() {
        // 测试宿主里不做任何启动工作：目录扫描、图标预热、热键注册会在
        // 后台抢 CPU，基准测试测到的就不是被测代码的耗时了。
        guard !AppEnvironment.isRunningTests else { return }
        // 先写入扫描配置再触发刷新：refresh 内部用 Task 延后执行，
        // 顺序颠倒时一旦 refresh 变成同步就会用默认值扫描 /System/Applications，
        // 「显示系统应用」关闭会失效。
        catalog.includeSystemApps = settings.showSystemApps
        catalog.refresh()
        catalog.startMonitoring()
        if settings.autoCheckUpdates {
            updateManager.startAutoCheck()
        }
        settings.$autoCheckUpdates
            .sink { [weak self] enabled in
                guard let self else { return }
                if enabled {
                    self.updateManager.startAutoCheck()
                } else {
                    self.updateManager.stopAutoCheck()
                }
            }
            .store(in: &cancellables)
        controller.attachCatalog(catalog)
        controller.attachSettings(settings)
        settings.$showSystemApps
            .sink { [weak self] enabled in
                guard let self else { return }
                self.catalog.includeSystemApps = enabled
                self.catalog.refresh()
            }
            .store(in: &cancellables)
        shortcuts = ShortcutManager(keyCode: settings.hotkeyKeyCode, modifiers: settings.hotkeyModifiers) { [weak self] in
            self?.controller.toggle()
        }
        settings.hotkeyConflict = !(shortcuts?.isRegistered ?? true)
        settings.$hotkeyKeyCode
            .combineLatest(settings.$hotkeyModifiers)
            .dropFirst()
            .sink { [weak self] keyCode, modifiers in
                guard let self else { return }
                // 录制期间暂停热键：HotkeyRecorderView 先写 keyCode 再写 modifiers，
                // 会触发两次这里。没有这个标记，暂停刚生效就被重新注册回去，
                // 录制中按下的键会被全局热键吞掉。
                guard !self.isHotkeyPaused else { return }
                self.settings.hotkeyConflict = !(self.shortcuts?.register(keyCode: keyCode, modifiers: modifiers) ?? true)
            }
            .store(in: &cancellables)
        // 后台扫描完成后（首次发布非空列表）再预热图标
        catalog.$apps
            .filter { !$0.isEmpty }
            .first()
            .sink { apps in
                let urls = apps.compactMap(\.url)
                Task.detached(priority: .background) {
                    await IconStore.shared.prewarm(urls: urls)
                }
            }
            .store(in: &cancellables)
    }

    /// 快捷键录制期间暂停全局热键，避免录制 F 键时触发 EasyLaunchPad。
    /// 暂停状态必须记下来：热键的两项设置是分开写的，订阅会连触发两次，
    /// 不记录就会在暂停期间又把热键注册回去。
    func setHotkeyPaused(_ paused: Bool) {
        guard paused != isHotkeyPaused else { return }
        isHotkeyPaused = paused
        if paused {
            shortcuts?.unregister()
        } else {
            settings.hotkeyConflict = !(shortcuts?.register(keyCode: settings.hotkeyKeyCode, modifiers: settings.hotkeyModifiers) ?? true)
        }
    }
}
