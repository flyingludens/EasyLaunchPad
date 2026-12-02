import Foundation

/// 语义化版本（MAJOR.MINOR.PATCH），用于更新比较。
struct Version: Equatable, Comparable, CustomStringConvertible {
    let major: Int
    let minor: Int
    let patch: Int

    init(major: Int, minor: Int, patch: Int) {
        self.major = major
        self.minor = minor
        self.patch = patch
    }

    /// 解析 "0.1.0" / "v0.1.0" / "V1.2.3" / "1.2.3-beta.1" / "1.2.3+build"。
    ///
    /// 规则：
    /// - 前缀 `v`/`V` 可有可无
    /// - 预发布（`-`）与构建元数据（`+`）丢弃，只比核心版本号
    /// - 允许省略 patch（"1.2" → 1.2.0），但每一段都必须是纯数字
    ///
    /// 每一段都严格校验：`"1.2.x"` 不能解析成 1.2.0。静默降级会让
    /// 远端 tag 的版本号被低估，进而漏掉更新。
    init?(_ string: String) {
        var cleaned = string.trimmingCharacters(in: .whitespaces)
        if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
            cleaned.removeFirst()
        }
        // 只保留核心版本号部分
        if let cut = cleaned.firstIndex(where: { $0 == "-" || $0 == "+" }) {
            cleaned = String(cleaned[cleaned.startIndex..<cut])
        }
        let segments = cleaned.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(segments.count) else { return nil }
        let numbers = segments.map { Int($0) }
        guard numbers.allSatisfy({ $0 != nil }), let major = numbers[0] else { return nil }
        self.major = major
        self.minor = numbers.count > 1 ? numbers[1]! : 0
        self.patch = numbers.count > 2 ? numbers[2]! : 0
    }

    static func < (lhs: Version, rhs: Version) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        return lhs.patch < rhs.patch
    }

    var description: String {
        "\(major).\(minor).\(patch)"
    }
}
