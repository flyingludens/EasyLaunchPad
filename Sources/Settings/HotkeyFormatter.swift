import AppKit
import Carbon.HIToolbox

enum HotkeyFormatter {
    private static let keyNames: [Int: String] = {
        var map: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "Return", kVK_Escape: "Esc",
            kVK_Delete: "Delete", kVK_ForwardDelete: "Forward Delete",
            kVK_Tab: "Tab", kVK_Home: "Home", kVK_End: "End",
            kVK_PageUp: "Page Up", kVK_PageDown: "Page Down",
            kVK_LeftArrow: "←", kVK_RightArrow: "→",
            kVK_UpArrow: "↑", kVK_DownArrow: "↓",
            kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4",
            kVK_F5: "F5", kVK_F6: "F6", kVK_F7: "F7", kVK_F8: "F8",
            kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
            kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16",
            kVK_F17: "F17", kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
        ]
        let letters: [(Int, String)] = [
            (kVK_ANSI_A, "A"), (kVK_ANSI_B, "B"), (kVK_ANSI_C, "C"), (kVK_ANSI_D, "D"),
            (kVK_ANSI_E, "E"), (kVK_ANSI_F, "F"), (kVK_ANSI_G, "G"), (kVK_ANSI_H, "H"),
            (kVK_ANSI_I, "I"), (kVK_ANSI_J, "J"), (kVK_ANSI_K, "K"), (kVK_ANSI_L, "L"),
            (kVK_ANSI_M, "M"), (kVK_ANSI_N, "N"), (kVK_ANSI_O, "O"), (kVK_ANSI_P, "P"),
            (kVK_ANSI_Q, "Q"), (kVK_ANSI_R, "R"), (kVK_ANSI_S, "S"), (kVK_ANSI_T, "T"),
            (kVK_ANSI_U, "U"), (kVK_ANSI_V, "V"), (kVK_ANSI_W, "W"), (kVK_ANSI_X, "X"),
            (kVK_ANSI_Y, "Y"), (kVK_ANSI_Z, "Z"),
            (kVK_ANSI_0, "0"), (kVK_ANSI_1, "1"), (kVK_ANSI_2, "2"), (kVK_ANSI_3, "3"),
            (kVK_ANSI_4, "4"), (kVK_ANSI_5, "5"), (kVK_ANSI_6, "6"), (kVK_ANSI_7, "7"),
            (kVK_ANSI_8, "8"), (kVK_ANSI_9, "9"),
            // 标点键：⌘, / ⌘. / ⌘/ 是极常见的组合，
            // 缺映射时界面会退化成 "Key 43"，用户无法确认自己录了什么。
            (kVK_ANSI_Minus, "-"), (kVK_ANSI_Equal, "="),
            (kVK_ANSI_Comma, ","), (kVK_ANSI_Period, "."),
            (kVK_ANSI_Slash, "/"), (kVK_ANSI_Backslash, "\\"),
            (kVK_ANSI_Semicolon, ";"), (kVK_ANSI_Quote, "'"),
            (kVK_ANSI_LeftBracket, "["), (kVK_ANSI_RightBracket, "]"),
            (kVK_ANSI_Grave, "`"),
            // 小键盘
            (kVK_ANSI_Keypad0, "Num 0"), (kVK_ANSI_Keypad1, "Num 1"),
            (kVK_ANSI_Keypad2, "Num 2"), (kVK_ANSI_Keypad3, "Num 3"),
            (kVK_ANSI_Keypad4, "Num 4"), (kVK_ANSI_Keypad5, "Num 5"),
            (kVK_ANSI_Keypad6, "Num 6"), (kVK_ANSI_Keypad7, "Num 7"),
            (kVK_ANSI_Keypad8, "Num 8"), (kVK_ANSI_Keypad9, "Num 9"),
            (kVK_ANSI_KeypadDecimal, "Num ."), (kVK_ANSI_KeypadPlus, "Num +"),
            (kVK_ANSI_KeypadMinus, "Num -"), (kVK_ANSI_KeypadMultiply, "Num *"),
            (kVK_ANSI_KeypadDivide, "Num /"), (kVK_ANSI_KeypadEnter, "Num Enter"),
            (kVK_ANSI_KeypadEquals, "Num ="), (kVK_ANSI_KeypadClear, "Num Clear"),
        ]
        for (code, name) in letters {
            map[Int(code)] = name
        }
        return map
    }()

    static let functionKeys: Set<Int> = {
        Set([kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9,
             kVK_F10, kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17,
             kVK_F18, kVK_F19, kVK_F20])
    }()

    static func keyName(_ keyCode: UInt32) -> String {
        keyNames[Int(keyCode)] ?? "Key \(keyCode)"
    }

    /// 键位是否有可读名称。用于录制时拒绝界面无法展示的键，
    /// 否则用户会看到 "Key 41" 这种无法确认的占位文本。
    static func hasReadableName(keyCode: UInt32) -> Bool {
        keyNames[Int(keyCode)] != nil
    }

    /// 只保留本应用认识的修饰位。
    /// 存储里可能残留 alphaLock / fn 等高位，注册时 Carbon 会按完整位注册，
    /// 而显示只渲染四类修饰键，导致「显示的组合」与「真实注册的组合」不一致。
    static func knownModifiers(_ modifiers: UInt32) -> UInt32 {
        modifiers & UInt32(cmdKey | shiftKey | optionKey | controlKey)
    }

    static func modifiersText(_ modifiers: UInt32) -> String {
        let known = knownModifiers(modifiers)
        var out = ""
        if known & UInt32(controlKey) != 0 { out += "⌃" }
        if known & UInt32(optionKey) != 0 { out += "⌥" }
        if known & UInt32(shiftKey) != 0 { out += "⇧" }
        if known & UInt32(cmdKey) != 0 { out += "⌘" }
        return out
    }

    static func displayText(keyCode: UInt32, modifiers: UInt32) -> String {
        let mods = modifiersText(modifiers)
        return mods.isEmpty ? keyName(keyCode) : mods + keyName(keyCode)
    }
}
