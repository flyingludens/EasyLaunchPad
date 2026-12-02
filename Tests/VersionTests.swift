import XCTest
@testable import EasyLaunchPad

final class VersionTests: XCTestCase {
    func testParseBasic() {
        XCTAssertEqual(Version("0.1.0"), Version(major: 0, minor: 1, patch: 0))
        XCTAssertEqual(Version("1.2.3"), Version(major: 1, minor: 2, patch: 3))
    }

    func testParseWithVPrefix() {
        XCTAssertEqual(Version("v0.1.0"), Version(major: 0, minor: 1, patch: 0))
        XCTAssertEqual(Version("v2.0.0"), Version(major: 2, minor: 0, patch: 0))
    }

    /// 大写 V 也必须能解析：GitHub tag 两种写法都常见。
    func testParseWithUppercaseVPrefix() {
        XCTAssertEqual(Version("V2.5.3"), Version(major: 2, minor: 5, patch: 3))
    }

    func testParseMissingPatch() {
        XCTAssertEqual(Version("0.1"), Version(major: 0, minor: 1, patch: 0))
        XCTAssertEqual(Version("3"), Version(major: 3, minor: 0, patch: 0))
    }

    /// 预发布与构建元数据丢弃，只比核心版本号。
    func testParseDropsPrereleaseAndBuildMetadata() {
        XCTAssertEqual(Version("1.2.3-beta.1"), Version(major: 1, minor: 2, patch: 3))
        XCTAssertEqual(Version("1.2.3+build.7"), Version(major: 1, minor: 2, patch: 3))
        XCTAssertEqual(Version("v1.2.3-rc.2+sha.abc"), Version(major: 1, minor: 2, patch: 3))
    }

    func testParseInvalid() {
        XCTAssertNil(Version(""))
        XCTAssertNil(Version("   "))
        XCTAssertNil(Version("v"))
        XCTAssertNil(Version("abc"))
        XCTAssertNil(Version("1.x.3"))
        XCTAssertNil(Version("x.2.3"))
    }

    /// 非数字段不能被静默当成 0：`1.2.x` 若解析成 1.2.0，
    /// 远端 tag 的版本会被低估，更新被漏掉。
    func testNonNumericPatchIsRejectedNotDefaultedToZero() {
        XCTAssertNil(Version("1.2.x"), "非数字 patch 必须解析失败，不能静默降级为 0")
    }

    /// 空段会让后续段错位，必须拒绝而不是丢弃。
    func testEmptySegmentIsRejected() {
        XCTAssertNil(Version("1..3"))
        XCTAssertNil(Version("1.2."))
    }

    /// 段数超过 3 不合法。
    func testTooManySegmentsIsRejected() {
        XCTAssertNil(Version("1.2.3.4"))
    }

    func testWhitespaceIsTrimmed() {
        XCTAssertEqual(Version("  2.5.3  "), Version(major: 2, minor: 5, patch: 3))
    }

    func testCompare() {
        XCTAssertLessThan(Version("0.1.0")!, Version("0.2.0")!)
        XCTAssertLessThan(Version("0.2.0")!, Version("0.2.1")!)
        XCTAssertLessThan(Version("1.9.9")!, Version("2.0.0")!)
        XCTAssertEqual(Version("0.1.0")!, Version("0.1.0")!)
        XCTAssertGreaterThan(Version("0.3.0")!, Version("0.2.9")!)
    }

    /// 核心版本号相同即相等，预发布后缀不参与比较。
    func testPrereleaseComparesByCoreVersion() {
        XCTAssertEqual(Version("2.0.0-beta")!, Version("2.0.0")!)
    }

    func testDescription() {
        XCTAssertEqual(Version("v1.2.3")!.description, "1.2.3")
    }
}
