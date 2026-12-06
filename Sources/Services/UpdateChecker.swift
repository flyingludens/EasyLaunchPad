import Foundation

/// GitHub Release 信息（版本 + PKG 资产）。
struct ReleaseInfo: Equatable {
    let version: Version
    let tag: String
    let packageURL: URL
    let sha256: String
}

enum UpdateError: LocalizedError {
    case noRelease
    case invalidVersion(String)
    case noPackageAsset
    case missingDigest(String)
    case network(Int)
    case checksumMismatch
    case expandFailed
    case rateLimited(resetAt: Date?)
    /// 304 但本地缓存已过期——内部信号，不向外抛。
    case notModifiedWithoutCache
    case appNotFound
    case installFailed(String)

    var errorDescription: String? {
        switch self {
        case .noRelease: return "未找到 Release"
        case .invalidVersion(let tag): return "Release 版本号无法解析：\(tag)"
        case .noPackageAsset: return "Release 中未找到 PKG 资产"
        case .missingDigest(let name): return "\(name) 缺少 SHA-256 校验值，无法安全更新"
        case .network(let code): return "网络请求失败（HTTP \(code)）"
        case .checksumMismatch: return "下载文件校验失败"
        case .expandFailed: return "无法展开安装包"
        case .rateLimited(let resetAt):
            guard let resetAt else { return "GitHub API 限流（未认证 60 次/小时），请稍后重试" }
            let minutes = max(1, Int(resetAt.timeIntervalSinceNow / 60) + 1)
            return "GitHub API 限流（未认证 60 次/小时，按出口 IP 计数），约 \(minutes) 分钟后可重试"
        case .notModifiedWithoutCache: return "更新信息已过期，请重试"
        case .appNotFound: return "安装包中未找到应用"
        case .installFailed(let message): return "安装失败：\(message)"
        }
    }
}

/// 从 GitHub Releases 检查最新版本。
@MainActor
final class UpdateChecker {
    static let repo = "flyingludens/EasyLaunchPad"

    private let cache = ReleaseCache()

    /// 发布清单的地址：GitHub Release 的普通下载端点，不经过 REST API。
    ///
    /// 为什么要它：API 未认证配额 60 次/小时且按出口 IP 计数，走代理时与同一
    /// 出口上的所有人共享。实测本机经代理请求 API 长期 403，而 Release 下载
    /// 端点正常——清单就把「最新版本 + 校验值」从被限流的接口里挪了出来。
    static let manifestURL = URL(
        string: "https://github.com/" + repo + "/releases/latest/download/latest.json"
    )!

    /// 获取最新 release 的版本与 PKG 资产信息。
    ///
    /// 流程与失败时的行为：
    /// - 200：解析后写入缓存与 ETag；
    /// - 304：说明内容没变，用缓存（GitHub 不计 304 入限流）；
    /// - 403 / 429：未认证配额用尽（按出口 IP，走代理时与他人共享）。
    ///   此时若缓存未过期，照旧返回缓存，升级流程不受影响；
    ///   否则报 `rateLimited`，并说清多久后可试——而不是笼统的「网络请求失败」。
    func fetchLatest() async throws -> ReleaseInfo {
        // 一级：发布清单。不占 API 配额，限流时照样可用。
        if let manifest = try? await fetchManifest() {
            cache.store(manifest, etag: cache.etag)
            return manifest
        }
        // 二级：API（带 ETag 与缓存兜底）。
        do {
            return try await fetch(conditional: true)
        } catch UpdateError.notModifiedWithoutCache {
            // 缓存已过期但服务端说没变：去掉条件头再要一次完整响应。
            cache.clearETag()
            return try await fetch(conditional: false)
        }
    }

    private func fetch(conditional: Bool) async throws -> ReleaseInfo {
        let url = URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("EasyLaunchPad/\(currentVersionString)", forHTTPHeaderField: "User-Agent")
        if conditional, let etag = cache.etag {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw UpdateError.network(-1)
        }
        switch http.statusCode {
        case 200:
            let release = try Self.parse(data)
            cache.store(release, etag: http.value(forHTTPHeaderField: "ETag"))
            return release
        case 304:
            guard let cached = cache.fresh() else { throw UpdateError.notModifiedWithoutCache }
            return cached
        case 403, 429:
            if let cached = cache.fresh() { return cached }
            throw UpdateError.rateLimited(resetAt: Self.resetDate(from: http))
        default:
            throw UpdateError.network(http.statusCode)
        }
    }

    /// 读发布清单（`latest.json`）：`{"tag","package","sha256"}`。
    private func fetchManifest() async throws -> ReleaseInfo {
        var request = URLRequest(url: Self.manifestURL)
        request.setValue("EasyLaunchPad/\(currentVersionString)", forHTTPHeaderField: "User-Agent")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw UpdateError.network((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try Self.parseManifest(data)
    }

    /// 解析发布清单。纯函数，便于用固定 JSON 覆盖各种坏形状。
    nonisolated static func parseManifest(_ data: Data) throws -> ReleaseInfo {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag"] as? String,
              let version = Version(tag),
              let assetName = json["package"] as? String,
              assetName.hasSuffix(".pkg"),
              let sha = json["sha256"] as? String,
              isValidSHA256(sha)
        else { throw UpdateError.noRelease }
        guard let url = URL(string: "https://github.com/\(repo)/releases/download/\(tag)/\(assetName)") else {
            throw UpdateError.noPackageAsset
        }
        return ReleaseInfo(version: version, tag: tag, packageURL: url, sha256: sha)
    }

    /// `X-RateLimit-Reset` 是 Unix 秒；缺失时返回 nil，由文案退化为「稍后重试」。
    nonisolated static func resetDate(from response: HTTPURLResponse) -> Date? {
        guard let raw = response.value(forHTTPHeaderField: "X-RateLimit-Reset"),
              let seconds = TimeInterval(raw) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    /// 解析 GitHub Release JSON。
    ///
    /// 纯函数：这段决定「能不能升级」，而网络在测试里不可控。
    /// 抽出来之后可以用固定 JSON 覆盖「有 PKG」「缺 digest」「只有别的资产」
    /// 这些形状，不必联网。
    nonisolated static func parse(_ data: Data) throws -> ReleaseInfo {
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw UpdateError.noRelease
        }
        guard let tag = json["tag_name"] as? String else {
            throw UpdateError.noRelease
        }
        // tag 解析失败单独报错：仓库确实有 Release，只是版本号不合规范，
        // 报「未找到 Release」会让用户以为发布不存在。
        guard let version = Version(tag) else {
            throw UpdateError.invalidVersion(tag)
        }
        guard let assets = json["assets"] as? [[String: Any]] else {
            throw UpdateError.noPackageAsset
        }
        for asset in assets {
            guard let name = asset["name"] as? String, name.hasSuffix(".pkg"),
                  let urlString = asset["browser_download_url"] as? String,
                  let url = URL(string: urlString)
            else { continue }
            // digest 是 GitHub 较晚才提供的元数据，老 Release 没有。
            // 缺 digest 不该当成「没有 PKG」——那是误导，用户会以为资产不存在。
            let sha = (asset["digest"] as? String)
                .map { $0.hasPrefix("sha256:") ? String($0.dropFirst(7)) : $0 }
                .flatMap { isValidSHA256($0) ? $0 : nil }
            guard let sha else { throw UpdateError.missingDigest(name) }
            return ReleaseInfo(version: version, tag: tag, packageURL: url, sha256: sha)
        }
        throw UpdateError.noPackageAsset
    }

    /// SHA-256 必须是 64 位十六进制。空串、`sha512:...` 之类会让后续比对
    /// 一律失败并报「校验失败」，掩盖真实的元数据问题。
    nonisolated private static func isValidSHA256(_ value: String) -> Bool {
        value.count == 64 && value.allSatisfy(\.isHexDigit)
    }

    private var currentVersionString: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }
}
