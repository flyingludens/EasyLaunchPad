import Foundation

/// 最近一次成功获取的 Release 信息（含 ETag）。
///
/// 为什么要有这份缓存：GitHub 对**未认证** API 限流 60 次/小时，且按出口 IP
/// 计数。应用走系统代理时，这个额度由同一个代理出口上的所有用户共享，
/// 一旦被别的客户端用光，本机请求会拿到 `403 rate limit exceeded`。
/// 用户看到的是「网络请求失败」，但重试也不会立刻好转。
///
/// 缓存让「上次确实见过的最新版」在限流期间仍然可用：判定要不要升级、
/// 下载地址、校验值都够用，不必再问 API。ETag 同时让常规检查走 304，
/// 按 GitHub 的规则 304 不计入限流。
struct ReleaseCache {
    /// 缓存可信时长。超过之后宁可报错，也不拿旧信息假装是最新版本。
    static let maxAge: TimeInterval = 24 * 3600

    private enum Key {
        static let tag = "updateCacheTag"
        static let packageURL = "updateCachePackageURL"
        static let sha256 = "updateCacheSHA256"
        static let fetchedAt = "updateCacheFetchedAt"
        static let etag = "updateCacheETag"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var etag: String? {
        defaults.string(forKey: Key.etag)
    }

    func clearETag() {
        defaults.removeObject(forKey: Key.etag)
    }

    func store(_ release: ReleaseInfo, etag: String?) {
        defaults.set(release.tag, forKey: Key.tag)
        defaults.set(release.packageURL.absoluteString, forKey: Key.packageURL)
        defaults.set(release.sha256, forKey: Key.sha256)
        defaults.set(Date(), forKey: Key.fetchedAt)
        if let etag {
            defaults.set(etag, forKey: Key.etag)
        } else {
            defaults.removeObject(forKey: Key.etag)
        }
    }

    /// 取缓存。超过 `maxAge` 或字段缺失/损坏时返回 nil。
    func fresh(now: Date = Date(), maxAge: TimeInterval = ReleaseCache.maxAge) -> ReleaseInfo? {
        guard let tag = defaults.string(forKey: Key.tag),
              let version = Version(tag),
              let rawURL = defaults.string(forKey: Key.packageURL),
              let url = URL(string: rawURL),
              let sha = defaults.string(forKey: Key.sha256),
              let fetchedAt = defaults.object(forKey: Key.fetchedAt) as? Date,
              now.timeIntervalSince(fetchedAt) >= 0,
              now.timeIntervalSince(fetchedAt) <= maxAge
        else { return nil }
        return ReleaseInfo(version: version, tag: tag, packageURL: url, sha256: sha)
    }
}
