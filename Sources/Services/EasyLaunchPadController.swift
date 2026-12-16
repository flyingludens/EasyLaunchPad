import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI

@MainActor
final class EasyLaunchPadController: ObservableObject {
    @Published private(set) var isVisible = false
    @Published private(set) var deleteMode = false

    private var window: EasyLaunchPadWindow?
    private var keyMonitor: Any?
    private var flagsMonitor: Any?
    private var gestureMonitor: Any?
    private var catalog: AppCatalog?
    private var settings: EasyLaunchPadSettings?
    private var cancellables: Set<AnyCancellable> = []

    /// 推进「本次呼出」的序号。测试里也用它复现一次呼出触发的视图侧工作。
    func advanceShowSequence() {
        showSequence &+= 1
    }

    /// The screen the launchpad currently targets (mouse screen at show time).
    private(set) var currentScreen: NSScreen?

    /// Set by the content view to handle navigation keys. Return true to consume the event.
    var keyHandler: ((NSEvent) -> Bool)?

    /// Set by the content view to handle trackpad gestures. Return true to consume the event.
    var gestureHandler: ((NSEvent) -> Bool)?

    /// 当前注册 handler 的视图标识。
    /// show() 会换掉 contentView，旧视图的 onDisappear 不保证早于新视图的
    /// onAppear 执行；不带标识地清空会把刚注册的 handler 抹掉，
    /// 导致本次显示期间键盘与手势全部失效。
    private(set) var handlerOwner: UUID?

    func setHandlers(owner: UUID, key: @escaping (NSEvent) -> Bool, gesture: @escaping (NSEvent) -> Bool) {
        handlerOwner = owner
        keyHandler = key
        gestureHandler = gesture
    }

    /// 只在调用方仍是当前 handler 所有者时才清空。
    func clearHandlers(owner: UUID) {
        guard handlerOwner == owner else { return }
        handlerOwner = nil
        keyHandler = nil
        gestureHandler = nil
    }

    @Published private(set) var gridLayout = GridLayout(columns: 10, rows: 6)

    /// 每次呼出自增。视图靠它做「本次呼出」的重置（清搜索、复位选中、
    /// 重放入场动画），因此 hosting view 可以常驻，不必每次重建。
    @Published private(set) var showSequence = 0

    /// 常驻的 hosting view。以前每次 show() 都新建一个、hide() 时置 nil，
    /// 代价是每次呼出都要重新构造并首分布局整棵视图树——实测 81 个应用下
    /// 这一步约 73 ms（见 Tests/PerfBenchTests），而目录扫描只要 1.3 ms。
    private var hostingView: NSHostingView<AnyView>?

    func attachCatalog(_ catalog: AppCatalog) {
        self.catalog = catalog
    }

    func attachSettings(_ settings: EasyLaunchPadSettings) {
        self.settings = settings
        // @Published 在 willSet 发布：sink 触发时属性仍是旧值，
        // 必须使用传入的新值而不是回读属性。
        settings.$iconSize
            .sink { [weak self] newSize in
                self?.recomputeGridLayout(size: newSize)
            }
            .store(in: &cancellables)
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    func show() {
        guard !isVisible else { return }
        let target = Self.targetScreen()
        currentScreen = target
        recomputeGridLayout()
        // 每次显示都从「非删除模式」开始：Option 键可能在上次隐藏后
        // 于其他窗口被按下，残留的 true 会让图标一打开就抖动。
        deleteMode = false

        NSApp.activate(ignoringOtherApps: true)

        let window: EasyLaunchPadWindow
        if let existing = self.window {
            window = existing
        } else {
            window = EasyLaunchPadWindow(
                contentRect: target.frame,
                styleMask: [.borderless, .fullSizeContentView],
                backing: .buffered,
                defer: false,
                screen: target
            )
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.appearance = NSAppearance(named: .darkAqua)
            // 层级必须压过 Dock(20) 与菜单栏(24)，让启动器覆盖全屏；
            // 但不能高到盖住输入法候选窗——候选窗在 .popUpMenu(101)，
            // 之前用 .screenSaver(1000) 把候选框整个压在了下面，
            // 表现为「搜索框无法输入中文」：候选词根本看不见。
            window.level = NSWindow.Level(rawValue: 100)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary]
            self.window = window
            installMonitors()
        }

        window.setFrame(target.frame, display: false)
        if hostingView == nil {
            hostingView = makeHostingView()
            window.contentView = hostingView
        } else if window.contentView !== hostingView {
            window.contentView = hostingView
        }
        // 尺寸变化（换屏/换分辨率）后重新贴合内容区，不重建视图树
        if let hostingView, hostingView.frame.size != target.frame.size {
            hostingView.frame = NSRect(origin: .zero, size: target.frame.size)
        }
        advanceShowSequence()
        window.alphaValue = 0
        isVisible = true
        window.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.18
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().alphaValue = 1
        }
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        guard let window else { return }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            // 动画期间用户可能再次呼出（hide → show）。
            // 此时这个旧回调必须失效，否则会把刚显示出来的窗口 orderOut 掉，
            // 留下「isVisible 为 true 但窗口不可见、内容已清空」的坏状态。
            guard let self, !self.isVisible else { return }
            self.hideWindow()
        }
    }

    /// The screen under the mouse cursor; falls back to the main screen.
    private static func targetScreen() -> NSScreen {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) }
            ?? NSScreen.main
            ?? NSScreen.screens.first!
    }

    private func recomputeGridLayout(size: IconSizeLevel? = nil) {
        guard let target = currentScreen else { return }
        let level = size ?? settings?.iconSize ?? .medium
        // 走 LaunchpadLayoutMetrics：行数按「网格实际可用高度」推算。
        // 视图里搜索栏与上下间距共占 242pt，之前这里减 120，
        // 多算出来的那一行会被 GridPageView 的 .clipped() 裁掉，
        // 表现为小图标时最后一行图标名被切掉一半。
        gridLayout = LaunchpadLayoutMetrics.gridLayout(
            forWindowSize: target.frame.size,
            level: level
        )
    }

    private func makeHostingView() -> NSHostingView<AnyView> {
        let content = EasyLaunchPadView()
            .environmentObject(self)
        var root = AnyView(content)
        if let catalog {
            root = AnyView(content.environmentObject(catalog))
        }
        if let settings {
            root = AnyView(root.environmentObject(settings))
        }
        return NSHostingView(rootView: root)
    }

    private func installMonitors() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.window?.isKeyWindow == true else { return event }
            if let keyHandler, keyHandler(event) {
                return nil
            }
            if event.keyCode == UInt16(kVK_Escape), !event.modifierFlags.contains(.command) {
                self.hide()
                return nil
            }
            return event
        }
        flagsMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            guard let self else { return event }
            // 只在启动器自身可见且为 key window 时跟踪 Option：
            // 否则在设置窗口里按 Option 也会把 deleteMode 置为 true，
            // 下次呼出启动器时图标会莫名抖动、显示删除徽标。
            guard self.isVisible, self.window?.isKeyWindow == true else {
                if self.deleteMode { self.deleteMode = false }
                return event
            }
            self.deleteMode = event.modifierFlags.contains(.option)
            return event
        }
        gestureMonitor = NSEvent.addLocalMonitorForEvents(matching: [.swipe, .magnify, .scrollWheel]) { [weak self] event in
            guard let self, self.window?.isKeyWindow == true else { return event }
            if let gestureHandler, gestureHandler(event) {
                return nil
            }
            return event
        }
    }

    /// 只把窗口移出屏幕，保留 contentView：下次呼出直接复用，
    /// 省掉一次整棵视图树的构造与首分布局。
    private func hideWindow() {
        window?.orderOut(nil)
        deleteMode = false
    }

    /// 释放事件监视器。
    /// 本地监视器会拦截整个进程的 keyDown/flagsChanged/scrollWheel，
    /// 不显式移除就会随实例一直累积。
    deinit {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        if let flagsMonitor { NSEvent.removeMonitor(flagsMonitor) }
        if let gestureMonitor { NSEvent.removeMonitor(gestureMonitor) }
    }
}
