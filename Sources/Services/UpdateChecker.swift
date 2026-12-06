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
        case .appNotFound: return "安装包中未找到应用"
        case .installFailed(let message): return "安装失败：\(message)"
        }
    }
}

/// 从 GitHub Releases 检查最新版本。
@MainActor
final class UpdateChecker {
    static let repo = "flyingludens/EasyLaunchPad"

    /// 获取最新 release 的版本与 PKG 资产信息。
    func fetchLatest() async throws -> ReleaseInfo {
        let url = URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("EasyLaunchPad/\(currentVersionString)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw UpdateError.network((response as? HTTPURLResponse)?.statusCode ?? -1)
        }
        return try Self.parse(data)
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
