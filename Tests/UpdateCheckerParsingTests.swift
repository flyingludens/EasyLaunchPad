import XCTest
@testable import EasyLaunchPad

/// Release 解析是「能不能升级」的判定点，网络在测试里不可控，
/// 这里用固定 JSON 覆盖各种资产形状。
final class UpdateCheckerParsingTests: XCTestCase {
    private func json(assets: String, tag: String = "v2.7.0") -> Data {
        """
        {"tag_name": "\(tag)", "assets": [\(assets)]}
        """.data(using: .utf8)!
    }

    private let validSHA = String(repeating: "a1", count: 32)

    private func asset(name: String, digest: String?, url: String = "https://example.com/a.pkg") -> String {
        let digestField = digest.map { "\"digest\": \"\($0)\"" } ?? "\"digest\": null"
        return """
        {"name": "\(name)", "browser_download_url": "\(url)", \(digestField)}
        """
    }

    func testParsesPKGAssetWithDigest() throws {
        let data = json(assets: asset(name: "EasyLaunchPad-2.7.0.pkg", digest: "sha256:\(validSHA)"))
        let release = try UpdateChecker.parse(data)
        XCTAssertEqual(release.tag, "v2.7.0")
        XCTAssertEqual(release.version, Version(major: 2, minor: 7, patch: 0))
        XCTAssertEqual(release.sha256, validSHA)
        XCTAssertEqual(release.packageURL.absoluteString, "https://example.com/a.pkg")
    }

    /// 缺 digest 必须报缺校验值，不能报「没有资产」：
    /// 后者会误导用户以为发布不存在。
    func testMissingDigestIsReportedAsSuch() {
        let data = json(assets: asset(name: "EasyLaunchPad-2.7.0.pkg", digest: nil))
        XCTAssertThrowsError(try UpdateChecker.parse(data)) { error in
            guard case UpdateError.missingDigest(let name) = error else {
                return XCTFail("期望 missingDigest，实际 \(error)")
            }
            XCTAssertEqual(name, "EasyLaunchPad-2.7.0.pkg")
        }
    }

    /// 只有 DMG 的 Release（v2.6.x 时代）在新代码里必须明确报错，
    /// 而不是被静默跳过。
    func testDMGOnlyReleaseIsRejected() {
        let data = json(assets: asset(name: "EasyLaunchPad-2.7.0.dmg", digest: "sha256:\(validSHA)"))
        XCTAssertThrowsError(try UpdateChecker.parse(data)) { error in
            guard case UpdateError.noPackageAsset = error else {
                return XCTFail("期望 noPackageAsset，实际 \(error)")
            }
        }
    }

    /// 非 SHA-256 的 digest（比如 sha512 或半截值）按缺校验值处理。
    func testNonSHA256DigestIsRejected() {
        let data = json(assets: asset(name: "EasyLaunchPad-2.7.0.pkg", digest: "sha256:abc"))
        XCTAssertThrowsError(try UpdateChecker.parse(data)) { error in
            guard case UpdateError.missingDigest = error else {
                return XCTFail("期望 missingDigest，实际 \(error)")
            }
        }
    }

    /// 多个资产时取 PKG，忽略其它文件。
    func testPicksPKGAmongSeveralAssets() throws {
        let data = json(assets: """
            \(asset(name: "notes.txt", digest: nil)),
            \(asset(name: "EasyLaunchPad-2.7.0.pkg", digest: "sha256:\(validSHA)", url: "https://example.com/real.pkg"))
            """)
        let release = try UpdateChecker.parse(data)
        XCTAssertEqual(release.packageURL.absoluteString, "https://example.com/real.pkg")
    }

    func testInvalidVersionTagIsReported() {
        let data = json(assets: asset(name: "EasyLaunchPad-2.7.0.pkg", digest: "sha256:\(validSHA)"), tag: "latest")
        XCTAssertThrowsError(try UpdateChecker.parse(data)) { error in
            guard case UpdateError.invalidVersion = error else {
                return XCTFail("期望 invalidVersion，实际 \(error)")
            }
        }
    }

    // MARK: - 发布清单（限流期间的主入口）

    private func manifest(tag: String = "v2.7.1", asset: String = "EasyLaunchPad-2.7.1.pkg", sha: String? = nil) -> Data {
        """
        {"tag": "\(tag)", "package": "\(asset)", "sha256": "\(sha ?? validSHA)"}
        """.data(using: .utf8)!
    }

    func testManifestBuildsAssetURLFromConvention() throws {
        let release = try UpdateChecker.parseManifest(manifest())
        XCTAssertEqual(release.tag, "v2.7.1")
        XCTAssertEqual(release.sha256, validSHA)
        XCTAssertEqual(
            release.packageURL.absoluteString,
            "https://github.com/flyingludens/EasyLaunchPad/releases/download/v2.7.1/EasyLaunchPad-2.7.1.pkg"
        )
    }

    func testManifestRejectsNonPKGAsset() {
        XCTAssertThrowsError(try UpdateChecker.parseManifest(manifest(asset: "EasyLaunchPad-2.7.1.dmg"))) { error in
            guard case UpdateError.noRelease = error else {
                return XCTFail("期望 noRelease，实际 \(error)")
            }
        }
    }

    func testManifestRejectsBadDigest() {
        XCTAssertThrowsError(try UpdateChecker.parseManifest(manifest(sha: "deadbeef"))) { error in
            guard case UpdateError.noRelease = error else {
                return XCTFail("期望 noRelease，实际 \(error)")
            }
        }
    }

    func testManifestRejectsUnparsableTag() {
        XCTAssertThrowsError(try UpdateChecker.parseManifest(manifest(tag: "latest"))) { error in
            guard case UpdateError.noRelease = error else {
                return XCTFail("期望 noRelease，实际 \(error)")
            }
        }
    }

    func testMalformedJSONIsReportedAsNoRelease() {
        XCTAssertThrowsError(try UpdateChecker.parse(Data("not json".utf8))) { error in
            guard case UpdateError.noRelease = error else {
                return XCTFail("期望 noRelease，实际 \(error)")
            }
        }
    }
}
