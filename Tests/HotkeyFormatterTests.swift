import Carbon.HIToolbox
import XCTest
@testable import EasyLaunchPad

/// 快捷键显示与校验的回归测试。
///
/// 对应缺陷：键名映射只覆盖字母/数字/F 键，⌘, ⌘. ⌘/ 这类常见组合
/// 会退化成 "Key 43"，用户无法确认自己录了什么。
final class HotkeyFormatterTests: XCTestCase {

    func testLettersAndDigitsHaveReadableNames() {
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_A)), "A")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Z)), "Z")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_0)), "0")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_9)), "9")
    }

    func testFunctionKeysHaveReadableNames() {
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_F1)), "F1")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_F4)), "F4")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_F20)), "F20")
    }

    /// 标点键必须可读：这些是用户最常绑的组合键。
    func testPunctuationKeysHaveReadableNames() {
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Comma)), ",")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Period)), ".")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Slash)), "/")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Minus)), "-")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Equal)), "=")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Semicolon)), ";")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Quote)), "'")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_LeftBracket)), "[")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_RightBracket)), "]")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Backslash)), "\\")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Grave)), "`")
    }

    func testKeypadKeysHaveReadableNames() {
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_Keypad0)), "Num 0")
        XCTAssertEqual(HotkeyFormatter.keyName(UInt32(kVK_ANSI_KeypadEnter)), "Num Enter")
    }

    /// `hasReadableName` 用于录制时拒绝无法展示的键。
    func testHasReadableNameMatchesKeyNameTable() {
        XCTAssertTrue(HotkeyFormatter.hasReadableName(keyCode: UInt32(kVK_ANSI_A)))
        XCTAssertTrue(HotkeyFormatter.hasReadableName(keyCode: UInt32(kVK_ANSI_Comma)))
        // kVK_Help 未映射，界面会显示 "Key 114"，应被拒绝
        XCTAssertFalse(HotkeyFormatter.hasReadableName(keyCode: UInt32(kVK_Help)))
    }

    // MARK: - 修饰键

    func testModifiersTextOrderAndGlyphs() {
        XCTAssertEqual(HotkeyFormatter.modifiersText(0), "")
        XCTAssertEqual(HotkeyFormatter.modifiersText(UInt32(cmdKey)), "⌘")
        XCTAssertEqual(HotkeyFormatter.modifiersText(UInt32(controlKey)), "⌃")
        XCTAssertEqual(HotkeyFormatter.modifiersText(UInt32(optionKey)), "⌥")
        XCTAssertEqual(HotkeyFormatter.modifiersText(UInt32(shiftKey)), "⇧")
        XCTAssertEqual(
            HotkeyFormatter.modifiersText(UInt32(controlKey | optionKey | shiftKey | cmdKey)),
            "⌃⌥⇧⌘"
        )
    }

    /// 未知高位必须被过滤：存储里可能残留 alphaLock（0x0400）等位，
    /// 注册时按完整位注册、显示却只渲染四类，会造成「显示与真实不一致」。
    func testUnknownModifierBitsAreIgnored() {
        let alphaLock: UInt32 = 0x0400
        XCTAssertEqual(HotkeyFormatter.modifiersText(UInt32(cmdKey) | alphaLock), "⌘")
        XCTAssertEqual(HotkeyFormatter.knownModifiers(UInt32(cmdKey) | alphaLock), UInt32(cmdKey))
    }

    func testDisplayText() {
        XCTAssertEqual(
            HotkeyFormatter.displayText(keyCode: UInt32(kVK_F4), modifiers: 0),
            "F4"
        )
        XCTAssertEqual(
            HotkeyFormatter.displayText(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(cmdKey | optionKey)),
            "⌥⌘A"
        )
    }

    /// 功能键集合用于「无修饰键也可」的判定。
    func testFunctionKeysSet() {
        XCTAssertTrue(HotkeyFormatter.functionKeys.contains(Int(kVK_F4)))
        XCTAssertTrue(HotkeyFormatter.functionKeys.contains(Int(kVK_F20)))
        XCTAssertFalse(HotkeyFormatter.functionKeys.contains(Int(kVK_ANSI_A)))
    }
}
