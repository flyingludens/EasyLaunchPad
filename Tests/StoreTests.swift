import Carbon.HIToolbox
import XCTest
@testable import EasyLaunchPad

/// 设置持久化的回归测试。
///
/// 对应缺陷：
/// 1. `loadHotkeyKeyCode` 用 `value > 0` 判断是否已配置，而 `kVK_ANSI_A == 0`
///    是合法键码，用户录 ⌘A 后会被回退成 F4。
/// 2. `loadIconSize` 用 `IconSizeLevel(rawValue: integer(forKey:)) ?? .medium`，
///    键缺失时 integer 返回 0 正好是 `.small`，默认值永远不生效。
final class StoreTests: XCTestCase {

    override func setUp() {
        super.setUp()
        clearStoreKeys()
    }

    override func tearDown() {
        clearStoreKeys()
        super.tearDown()
    }

    private func clearStoreKeys() {
        let defaults = UserDefaults.standard
        for key in ["hotkeyKeyCode", "hotkeyModifiers", "iconSize",
                    "hiddenApps", "manualApps", "appOrder", "appAddedOrder",
                    "appAddedOrderRevision", "appOrderBasis", "backgroundOpacity",
                    "backgroundTransparency", "backgroundDim", "lastPageIndex"] {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: - 热键

    /// 键码 0（kVK_ANSI_A）是合法值，必须原样读回。
    func testHotkeyKeyCodeZeroIsPreserved() {
        XCTAssertEqual(kVK_ANSI_A, 0, "前提：A 的键码是 0，正是这条缺陷的触发条件")
        EasyLaunchPadStore.saveHotkey(keyCode: 0, modifiers: UInt32(cmdKey))
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyKeyCode(), 0, "⌘A 不能被回退成 F4")
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyModifiers(), UInt32(cmdKey))
    }

    func testHotkeyKeyCodeDefaultWhenMissing() {
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyKeyCode(), UInt32(kVK_F4))
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyModifiers(), 0)
    }

    func testHotkeyRoundTrip() {
        EasyLaunchPadStore.saveHotkey(keyCode: UInt32(kVK_F1), modifiers: UInt32(cmdKey | optionKey))
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyKeyCode(), UInt32(kVK_F1))
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyModifiers(), UInt32(cmdKey | optionKey))
    }

    /// 存储里被写入负数或超范围值时不能崩溃：`UInt32(negative)` 会 trap。
    func testHotkeyKeyCodeClampsOutOfRangeValue() {
        UserDefaults.standard.set(-1, forKey: "hotkeyKeyCode")
        XCTAssertNoThrow(EasyLaunchPadStore.loadHotkeyKeyCode())
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyKeyCode(), 0, "负数应钳制到 0，而不是崩溃")

        UserDefaults.standard.set(Int.max, forKey: "hotkeyKeyCode")
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyKeyCode(), UInt32.max, "超范围值应钳制到 UInt32.max")
    }

    func testHotkeyModifiersClampsOutOfRangeValue() {
        UserDefaults.standard.set(-5, forKey: "hotkeyModifiers")
        XCTAssertNoThrow(EasyLaunchPadStore.loadHotkeyModifiers())
        XCTAssertEqual(EasyLaunchPadStore.loadHotkeyModifiers(), 0)
    }

    // MARK: - 图标尺寸

    /// 键缺失时必须回落到 medium，不能因为 rawValue 0 == small 而落到 small。
    func testIconSizeDefaultIsMediumWhenMissing() {
        XCTAssertEqual(EasyLaunchPadStore.loadIconSize(), .medium,
                       "首次启动的默认尺寸是 medium，不是 small")
        XCTAssertEqual(IconSizeLevel.small.rawValue, 0,
                       "前提：small 的 rawValue 是 0，与 integer(forKey:) 的缺省返回值撞车")
    }

    func testIconSizeRoundTrip() {
        for level in IconSizeLevel.allCases {
            EasyLaunchPadStore.saveIconSize(level)
            XCTAssertEqual(EasyLaunchPadStore.loadIconSize(), level, "\(level.title) 应原样读回")
        }
    }

    /// 越界的原始值回落到默认，不崩溃。
    func testIconSizeInvalidRawValueFallsBack() {
        UserDefaults.standard.set(99, forKey: "iconSize")
        XCTAssertEqual(EasyLaunchPadStore.loadIconSize(), .medium)
    }

    // MARK: - 隐藏记录

    func testHiddenAppsRoundTrip() {
        let url = URL(fileURLWithPath: "/Applications/Example.app")
        let records = [
            HiddenAppRecord(id: "com.example.a", name: "示例 A", url: url),
            HiddenAppRecord(id: "com.example.b", name: "示例 B", url: nil),
        ]
        EasyLaunchPadStore.saveHiddenApps(records)
        XCTAssertEqual(EasyLaunchPadStore.loadHiddenApps(), records)
    }

    func testHiddenAppsEmptyWhenMissing() {
        XCTAssertEqual(EasyLaunchPadStore.loadHiddenApps(), [])
    }

    // MARK: - 应用顺序

    func testAppOrderRoundTrip() {
        let ids = ["com.example.c", "com.example.a", "com.example.b"]
        EasyLaunchPadStore.saveAppOrder(ids)
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrder(), ids)
    }

    func testAppOrderEmptyWhenMissing() {
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrder(), [])
    }

    // MARK: - 排列顺序依据

    func testAddedOrderRoundTrip() {
        let ids = ["com.example.b", "com.example.a"]
        EasyLaunchPadStore.saveAppAddedOrder(ids)
        XCTAssertEqual(EasyLaunchPadStore.loadAppAddedOrder(), ids)
    }

    func testAddedOrderEmptyWhenMissing() {
        XCTAssertEqual(EasyLaunchPadStore.loadAppAddedOrder(), [])
    }

    func testAddedOrderRevisionDefaultsToZeroAndRoundTrips() {
        XCTAssertEqual(EasyLaunchPadStore.loadAppAddedOrderRevision(), 0)
        EasyLaunchPadStore.saveAppAddedOrderRevision(1)
        XCTAssertEqual(EasyLaunchPadStore.loadAppAddedOrderRevision(), 1)
    }

    /// 首次使用（两个键都没有）默认按添加顺序。
    func testOrderBasisDefaultsToAdded() {
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), .added)
    }

    func testOrderBasisRoundTrip() {
        for basis in AppOrderBasis.allCases {
            EasyLaunchPadStore.saveAppOrderBasis(basis)
            XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), basis)
        }
    }

    func testOrderBasisInvalidRawValueFallsBackToAdded() {
        UserDefaults.standard.set("unknown", forKey: "appOrderBasis")
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), .added)
        UserDefaults.standard.set(42, forKey: "appOrderBasis")
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), .added)
    }

    /// 旧版本没有依据键：已经拖出过自定义顺序的用户升级后保持自定义。
    func testLegacyCustomOrderMigratesToCustomBasis() {
        EasyLaunchPadStore.saveAppOrder(["com.example.b", "com.example.a"])
        XCTAssertEqual(EasyLaunchPadStore.loadAppOrderBasis(), .custom)
    }

    // MARK: - 背景不透明度

    /// 默认必须是不透明的：首次使用不该看到桌面透出来。
    func testBackgroundOpacityDefaultIsOpaque() {
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 1, accuracy: 0.0001,
                       "默认应为完全不透明")
    }

    func testBackgroundOpacityRoundTrip() {
        for value in [0.0, 0.3, 0.65, 1.0] {
            EasyLaunchPadStore.saveBackgroundOpacity(value)
            XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), value, accuracy: 0.0001)
        }
    }

    /// 越界值回落到默认，不把 NaN/负数带进渲染。
    func testBackgroundOpacityOutOfRangeFallsBack() {
        UserDefaults.standard.set(5.0, forKey: "backgroundOpacity")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 1, accuracy: 0.0001)
        UserDefaults.standard.set(-1.0, forKey: "backgroundOpacity")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 1, accuracy: 0.0001)
    }

    /// 写入时钳制，避免把越界值存进去。
    func testBackgroundOpacitySaveClamps() {
        EasyLaunchPadStore.saveBackgroundOpacity(2.5)
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 1, accuracy: 0.0001)
        EasyLaunchPadStore.saveBackgroundOpacity(-3)
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 0, accuracy: 0.0001)
    }

    /// 旧版存的是透明度（0 = 不透明），迁移时要取反。
    /// 用户升级后设置不能丢，否则会突然变成全透明。
    func testLegacyTransparencyMigratesToOpacity() {
        UserDefaults.standard.set(0.65, forKey: "backgroundTransparency")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 0.35, accuracy: 0.0001,
                       "旧透明度 0.65 应迁移为不透明度 0.35")
        UserDefaults.standard.set(0.0, forKey: "backgroundTransparency")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 1, accuracy: 0.0001,
                       "旧透明度 0（不透明）应迁移为不透明度 1")
    }

    /// 更旧的「暗度」值与不透明度同向，直接沿用。
    func testLegacyBackgroundDimMigrates() {
        UserDefaults.standard.set(0.4, forKey: "backgroundDim")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 0.4, accuracy: 0.0001,
                       "旧暗度 0.4 应迁移为不透明度 0.4")
    }

    /// 新键优先于旧键：用户已经用新版本调过，不能被旧值覆盖回去。
    func testNewKeyTakesPrecedenceOverLegacy() {
        UserDefaults.standard.set(0.2, forKey: "backgroundOpacity")
        UserDefaults.standard.set(0.9, forKey: "backgroundTransparency")
        XCTAssertEqual(EasyLaunchPadStore.loadBackgroundOpacity(), 0.2, accuracy: 0.0001)
    }

    // MARK: - 停留页码

    /// 上次停在第 3 页，重开要回到第 3 页。
    func testLastPageIndexRoundTrip() {
        EasyLaunchPadStore.saveLastPageIndex(2)
        XCTAssertEqual(EasyLaunchPadStore.loadLastPageIndex(), 2)
    }

    /// 键缺失时从第一页开始。
    func testMissingLastPageIndexDefaultsToFirst() {
        XCTAssertEqual(EasyLaunchPadStore.loadLastPageIndex(), 0)
    }

    /// 坏值（负数）不能变成负页码；`defaults write` 也属于不可信输入。
    func testNegativeLastPageIndexClampsToZero() {
        EasyLaunchPadStore.saveLastPageIndex(-4)
        XCTAssertEqual(EasyLaunchPadStore.loadLastPageIndex(), 0)
    }

    /// 类型写错（字符串）时 `integer(forKey:)` 返回 0，而不是崩溃或乱跳。
    func testNonNumericLastPageIndexFallsBackToFirst() {
        UserDefaults.standard.set("third", forKey: "lastPageIndex")
        XCTAssertEqual(EasyLaunchPadStore.loadLastPageIndex(), 0)
    }

    /// 恢复时要收敛到现存页数内（应用被删到只剩一页时不能停在空页上）。
    func testRestoredPageIsClampedToExistingPages() {
        EasyLaunchPadStore.saveLastPageIndex(5)
        let restored = GridNavigation.page(
            EasyLaunchPadStore.loadLastPageIndex(),
            pageCounts: [60, 12]
        )
        XCTAssertEqual(restored, GridSelection(pageIndex: 1, itemIndex: 0))
    }
}
