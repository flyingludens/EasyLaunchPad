import XCTest
@testable import EasyLaunchPad

/// 限流兜底依赖这份缓存：缓存的形状不对，升级判定就会用到坏数据或者白白报错。
final class ReleaseCacheTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ReleaseCacheTests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        super.tearDown()
    }

    private let sha = String(repeating: "ab", count: 32)

    private func release(tag: String = "v2.7.1") -> ReleaseInfo {
        ReleaseInfo(
            version: Version(tag)!,
            tag: tag,
            packageURL: URL(string: "https://example.com/EasyLaunchPad-2.7.1.pkg")!,
            sha256: sha
        )
    }

    func testRoundTrip() {
        let cache = ReleaseCache(defaults: defaults)
        cache.store(release(), etag: "W/\"etag-1\"")
        let restored = cache.fresh()
        XCTAssertEqual(restored, release())
        XCTAssertEqual(cache.etag, "W/\"etag-1\"")
    }

    /// 超过可信时长就不该再拿旧版本信息去决定升级。
    func testExpiredEntryIsIgnored() {
        let cache = ReleaseCache(defaults: defaults)
        cache.store(release(), etag: nil)
        let later = Date().addingTimeInterval(ReleaseCache.maxAge + 60)
        XCTAssertNil(cache.fresh(now: later))
    }

    /// 时钟被往回调过（缓存时间在未来）时不采信。
    func testFutureTimestampIsIgnored() {
        let cache = ReleaseCache(defaults: defaults)
        cache.store(release(), etag: nil)
        let earlier = Date().addingTimeInterval(-3600)
        XCTAssertNil(cache.fresh(now: earlier))
    }

    /// 部分写入（例如写完 tag 就崩了）不能产出半个 ReleaseInfo。
    func testPartialEntryIsIgnored() {
        let cache = ReleaseCache(defaults: defaults)
        cache.store(release(), etag: nil)
        defaults.removeObject(forKey: "updateCacheSHA256")
        XCTAssertNil(cache.fresh())
    }

    func testClearETagKeepsReleaseInfo() {
        let cache = ReleaseCache(defaults: defaults)
        cache.store(release(), etag: "W/\"x\"")
        cache.clearETag()
        XCTAssertNil(cache.etag)
        XCTAssertEqual(cache.fresh(), release())
    }

    /// 限流错误要给出可重试时间，而不是笼统的「网络请求失败」。
    func testRateLimitResetDateIsParsed() {
        let response = HTTPURLResponse(
            url: URL(string: "https://api.github.com")!,
            statusCode: 403,
            httpVersion: "HTTP/2",
            headerFields: ["X-RateLimit-Reset": "1796581215"]
        )!
        let reset = UpdateChecker.resetDate(from: response)
        XCTAssertEqual(reset, Date(timeIntervalSince1970: 1_796_581_215))
    }

    func testRateLimitResetDateMissingIsNil() {
        let response = HTTPURLResponse(
            url: URL(string: "https://api.github.com")!,
            statusCode: 403,
            httpVersion: "HTTP/2",
            headerFields: [:]
        )!
        XCTAssertNil(UpdateChecker.resetDate(from: response))
    }

    func testRateLimitedMessageMentionsWait() {
        let error = UpdateError.rateLimited(resetAt: Date().addingTimeInterval(600))
        let text = error.errorDescription ?? ""
        XCTAssertTrue(text.contains("限流"), text)
        XCTAssertTrue(text.contains("分钟后"), text)
    }
}
