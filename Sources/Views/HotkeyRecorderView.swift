import AppKit
import Carbon.HIToolbox
import SwiftUI

struct HotkeyRecorderView: View {
    @EnvironmentObject private var settings: EasyLaunchPadSettings
    @State private var recording = false
    @State private var monitor: Any?
    @State private var hint: String?
    var onRecordingChange: (Bool) -> Void = { _ in }

    var body: some View {
        VStack(alignment: .trailing, spacing: Md.Spacing.space4) {
            FdButton(kind: .outlined) {
                beginRecording()
            } label: {
                Text(recording
                    ? "按下新快捷键…"
                    : HotkeyFormatter.displayText(keyCode: settings.hotkeyKeyCode, modifiers: settings.hotkeyModifiers))
                    .frame(minWidth: SwiftUITheme.Layout.hotkeyMinWidth)
            }
            if let hint {
                Text(hint)
                    .font(SwiftUITheme.Font.small)
                    .foregroundStyle(SwiftUITheme.ColorRole.error)
            }
        }
        .onDisappear {
            // 切走标签页时视图被移除；不摘掉事件监视器会继续吞掉所有按键，
            // 热键也停留在暂停注册状态。
            stopRecording()
        }
    }

    private func beginRecording() {
        // 防重入：录制中再次点击会覆盖 monitor，旧的永远无法移除，
        // 那个闭包会一直吞掉后续所有 keyDown 事件。
        guard !recording else { return }
        recording = true
        hint = nil
        onRecordingChange(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let keyCode = UInt32(event.keyCode)
            let modifiers = Self.carbonModifiers(for: event.modifierFlags)
            let isEscape = keyCode == UInt32(kVK_Escape)

            if isEscape && modifiers == 0 {
                stopRecording()
                return nil
            }
            // 只按 ⇧ 的字母/数字键不合法：Carbon 会把 ⇧A 全局占用，
            // 导致所有 App 里都无法输入大写 A。
            // 要求至少一个非 shift 修饰键，或纯功能键。
            let hasCommandLike = modifiers & UInt32(cmdKey | optionKey | controlKey) != 0
            let isFunctionKey = HotkeyFormatter.functionKeys.contains(Int(event.keyCode))
            guard hasCommandLike || (modifiers == 0 && isFunctionKey) else {
                showInvalidHint()
                return nil
            }
            // 键名不可读的键位（如 kVK_ANSI_Semicolon）无法在界面上确认，
            // 允许设置只会让用户不知道自己绑了什么。
            guard HotkeyFormatter.hasReadableName(keyCode: keyCode) else {
                showInvalidHint("这个键不支持，请换一个")
                return nil
            }
            settings.hotkeyKeyCode = keyCode
            settings.hotkeyModifiers = modifiers
            stopRecording()
            return nil
        }
    }

    private static func carbonModifiers(for flags: NSEvent.ModifierFlags) -> UInt32 {
        var mods: UInt32 = 0
        if flags.contains(.command) { mods |= UInt32(cmdKey) }
        if flags.contains(.control) { mods |= UInt32(controlKey) }
        if flags.contains(.option) { mods |= UInt32(optionKey) }
        if flags.contains(.shift) { mods |= UInt32(shiftKey) }
        return mods
    }

    private func showInvalidHint(_ message: String = "需要 ⌘⌥⌃ 或功能键") {
        hint = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            // 无条件清空：之前写成 `if !recording`，而这条提示恰恰是在
            // 录制中弹出的，条件永远不成立，红字会一直挂着。
            if hint == message {
                hint = nil
            }
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        recording = false
        hint = nil
        onRecordingChange(false)
    }
}
