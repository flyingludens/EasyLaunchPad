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
        static let appAddedOrder = "appAddedOrder"
        static let appAddedOrderRevision = "appAddedOrderRevision"
        static let appOrderBasis = "appOrderBasis"
        static let backgroundOpacity = "backgroundOpacity"
        /// 上次停留的页码，下次呼出与下次启动都从这里恢复。
        static let lastPageIndex = "lastPageIndex"
        /// 旧键：0 = 不透明，1 = 全透明。仅用于迁移。
        static let legacyBackgroundTransparency = "backgroundTransparency"
        /// 更旧的键：暗度，1 = 全黑。仅用于迁移。
        static let legacyBackgroundDim = "backgroundDim"
    }

    /// 背景不透明度（0 = 完全透明看得见桌面，1 = 完全不透明）。
    ///
    /// 默认 1（不透明）。这里存的是「不透明度」而不是「透明度」：
    /// 默认值要表达「不透明」，用 1 比用 0 直观，滑块向右拉也更符合
    /// 「背景越来越实」的直觉。
    ///
    /// 迁移：旧版存的是透明度（0 = 不透明），更旧版存的是暗度（1 = 全黑）。
    /// 两者都能直接换算成不透明度，用户升级后设置不丢。
    static func loadBackgroundOpacity() -> Double {
        if defaults.object(forKey: Key.backgroundOpacity) != nil {
            let value = defaults.double(forKey: Key.backgroundOpacity)
            return (0...1).contains(value) ? value : 1
        }
        if defaults.object(forKey: Key.legacyBackgroundTransparency) != nil {
            let transparency = defaults.double(forKey: Key.legacyBackgroundTransparency)
            return (0...1).contains(transparency) ? 1 - transparency : 1
        }
        if defaults.object(forKey: Key.legacyBackgroundDim) != nil {
            // 暗度越大越黑，与不透明度同向
            let dim = defaults.double(forKey: Key.legacyBackgroundDim)
            return (0...1).contains(dim) ? dim : 1
        }
        return 1
    }

    static func saveBackgroundOpacity(_ value: Double) {
        defaults.set(min(max(value, 0), 1), forKey: Key.backgroundOpacity)
    }

    /// 上次停留的页码。缺失或坏值（负数、非数字）按第一页处理：
    /// `integer(forKey:)` 在键缺失与类型不符时都返回 0，正好是期望的默认。
    static func loadLastPageIndex() -> Int {
        max(0, defaults.integer(forKey: Key.lastPageIndex))
    }

    static func saveLastPageIndex(_ index: Int) {
        defaults.set(max(0, index), forKey: Key.lastPageIndex)
    }

    static func loadAppOrder() -> [String] {
        defaults.stringArray(forKey: Key.appOrder) ?? []
    }

    static func saveAppOrder(_ ids: [String]) {
        defaults.set(ids, forKey: Key.appOrder)
    }

    /// 应用首次被目录收录的顺序。与自定义顺序分开存，
    /// 切回「按添加顺序」时仍能还原，拖动不会把它覆盖掉。
    static func loadAppAddedOrder() -> [String] {
        defaults.stringArray(forKey: Key.appAddedOrder) ?? []
    }

    static func saveAppAddedOrder(_ ids: [String]) {
        defaults.set(ids, forKey: Key.appAddedOrder)
    }

    /// 添加顺序的生成规则版本。旧版升级后没有该键（0），
    /// 需按 bundle 创建时间重建一次，修正早期按名称写入的添加顺序。
    static func loadAppAddedOrderRevision() -> Int {
        defaults.integer(forKey: Key.appAddedOrderRevision)
    }

    static func saveAppAddedOrderRevision(_ revision: Int) {
        defaults.set(revision, forKey: Key.appAddedOrderRevision)
    }

    /// 读取排列顺序依据。
    ///
    /// 旧版本没有这个键：已经拖过图标（存在自定义顺序）的用户保持自定义，
    /// 否则按添加顺序。未知原始值同样走这条回落。
    static func loadAppOrderBasis() -> AppOrderBasis {
        if let raw = defaults.string(forKey: Key.appOrderBasis),
           let basis = AppOrderBasis(rawValue: raw) {
            return basis
        }
        return loadAppOrder().isEmpty ? .fallback : .custom
    }

    static func saveAppOrderBasis(_ basis: AppOrderBasis) {
        defaults.set(basis.rawValue, forKey: Key.appOrderBasis)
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
