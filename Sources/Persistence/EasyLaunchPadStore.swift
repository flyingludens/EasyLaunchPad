import Carbon.HIToolbox
import Foundation

struct HiddenAppRecord: Codable, Equatable {
    let id: String
    let name: String
    let url: URL?
}

enum EasyLaunchPadStore {
    private static let defaults = UserDefaults.standard

    private enum Key {
        static let hiddenApps = "hiddenApps"
        static let manualApps = "manualApps"
        static let hotkeyKeyCode = "hotkeyKeyCode"
        static let hotkeyModifiers = "hotkeyModifiers"
        static let swipeEnabled = "gestureSwipeEnabled"
        static let pinchEnabled = "gesturePinchEnabled"
        static let autoStart = "autoStart"
        static let iconSize = "iconSize"
        static let iconEntryAnimation = "iconEntryAnimation"
        static let showSystemApps = "showSystemApps"
        static let autoCheckUpdates = "autoCheckUpdates"
        static let appOrder = "appOrder"
        static let backgroundTransparency = "backgroundTransparency"
        static let backgroundDim = "backgroundDim"
    }

    /// 背景透明度（0 = 完全不透明最暗，1 = 完全透明）。
    /// 兼容迁移旧版「暗度」值（dim = 1 - transparency）。
    static func loadBackgroundTransparency() -> Double {
        if defaults.object(forKey: Key.backgroundTransparency) != nil {
            let value = defaults.double(forKey: Key.backgroundTransparency)
            return (0...1).contains(value) ? value : 0.65
        }
        if defaults.object(forKey: Key.backgroundDim) != nil {
            let dim = defaults.double(forKey: Key.backgroundDim)
            return (0...1).contains(dim) ? 1 - dim : 0.65
        }
        return 0.65
    }

    static func saveBackgroundTransparency(_ value: Double) {
        defaults.set(value, forKey: Key.backgroundTransparency)
    }

    static func loadAppOrder() -> [String] {
        defaults.stringArray(forKey: Key.appOrder) ?? []
    }

    static func saveAppOrder(_ ids: [String]) {
        defaults.set(ids, forKey: Key.appOrder)
    }

    static func loadHiddenApps() -> [HiddenAppRecord] {
        guard let data = defaults.data(forKey: Key.hiddenApps),
              let records = try? JSONDecoder().decode([HiddenAppRecord].self, from: data)
        else { return [] }
        return records
    }

    static func saveHiddenApps(_ records: [HiddenAppRecord]) {
        if let data = try? JSONEncoder().encode(records) {
            defaults.set(data, forKey: Key.hiddenApps)
        }
    }

    static func loadManualURLs() -> [URL] {
        defaults.stringArray(forKey: Key.manualApps)?.compactMap(URL.init(string:)) ?? []
    }

    static func saveManualURLs(_ urls: [URL]) {
        defaults.set(urls.map(\.absoluteString), forKey: Key.manualApps)
    }

    // MARK: - Settings

    /// 读取热键键码。
    ///
    /// 不能用 `value > 0` 判断「是否已配置」：`kVK_ANSI_A == 0` 是合法键码，
    /// 用户录 ⌘A 后会被当成未设置而回退到 F4。
    /// `UInt32(...)` 直接转换遇到负数或超范围值会 trap，用 `clamping` 兜住
    /// ——UserDefaults 属于可被 `defaults write` 改写的不可信输入。
    static func loadHotkeyKeyCode() -> UInt32 {
        guard let value = defaults.object(forKey: Key.hotkeyKeyCode) as? Int else {
            return UInt32(kVK_F4)
        }
        return UInt32(clamping: value)
    }

    /// 热键成对写入：键码与修饰键必须同时生效。
    /// 分开写会留下「新键码 + 旧修饰键」的中间态，进程恰好退出时用户会得到
    /// 一个自己从未设置过的热键。
    static func saveHotkey(keyCode: UInt32, modifiers: UInt32) {
        defaults.set(Int(keyCode), forKey: Key.hotkeyKeyCode)
        defaults.set(Int(modifiers), forKey: Key.hotkeyModifiers)
    }

    static func loadHotkeyModifiers() -> UInt32 {
        guard let value = defaults.object(forKey: Key.hotkeyModifiers) as? Int else { return 0 }
        return UInt32(clamping: value)
    }

    static func loadSwipeEnabled() -> Bool {
        if defaults.object(forKey: Key.swipeEnabled) == nil { return true }
        return defaults.bool(forKey: Key.swipeEnabled)
    }

    static func saveSwipeEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.swipeEnabled)
    }

    static func loadPinchEnabled() -> Bool {
        if defaults.object(forKey: Key.pinchEnabled) == nil { return true }
        return defaults.bool(forKey: Key.pinchEnabled)
    }

    static func savePinchEnabled(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.pinchEnabled)
    }

    static func loadAutoStart() -> Bool {
        defaults.bool(forKey: Key.autoStart)
    }

    static func saveAutoStart(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.autoStart)
    }

    /// 读取图标尺寸。
    /// `small` 的 rawValue 是 0，与「键不存在时 integer() 返回 0」撞车，
    /// 必须先判断键是否存在，否则首次启动会落到 `.small` 而不是默认 `.medium`。
    static func loadIconSize() -> IconSizeLevel {
        guard defaults.object(forKey: Key.iconSize) != nil else { return .fallback }
        return IconSizeLevel(rawValue: defaults.integer(forKey: Key.iconSize)) ?? .fallback
    }

    static func saveIconSize(_ level: IconSizeLevel) {
        defaults.set(level.rawValue, forKey: Key.iconSize)
    }

    static func loadIconEntryAnimation() -> Bool {
        if defaults.object(forKey: Key.iconEntryAnimation) == nil { return true }
        return defaults.bool(forKey: Key.iconEntryAnimation)
    }

    static func saveIconEntryAnimation(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.iconEntryAnimation)
    }

    static func loadShowSystemApps() -> Bool {
        if defaults.object(forKey: Key.showSystemApps) == nil { return true }
        return defaults.bool(forKey: Key.showSystemApps)
    }

    static func saveShowSystemApps(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.showSystemApps)
    }

    static func loadAutoCheckUpdates() -> Bool {
        if defaults.object(forKey: Key.autoCheckUpdates) == nil { return true }
        return defaults.bool(forKey: Key.autoCheckUpdates)
    }

    static func saveAutoCheckUpdates(_ enabled: Bool) {
        defaults.set(enabled, forKey: Key.autoCheckUpdates)
    }
}
