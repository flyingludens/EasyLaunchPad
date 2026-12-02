import XCTest
@testable import EasyLaunchPad

/// PKG 安装脚本的回归测试。
///
/// 覆盖安装是这个项目的核心要求：用户装过一次之后，后续版本要能直接覆盖，
/// 不能要求先手动删旧版。两条约束都靠脚本保证，因此这里直接测脚本的语义，
/// 而不是测 Swift 代码。
final class InstallerScriptTests: XCTestCase {

    private var repoRoot: URL {
        // 测试运行在 .app 内，用 #filePath 定位仓库根
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // Tests/
            .deletingLastPathComponent()  // repo root
    }

    private func script(_ name: String) -> String {
        let url = repoRoot.appendingPathComponent("scripts/pkg/\(name)")
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    // MARK: - 脚本存在且可执行

    func testInstallerScriptsExistAndAreExecutable() throws {
        for name in ["preinstall", "postinstall"] {
            let url = repoRoot.appendingPathComponent("scripts/pkg/\(name)")
            XCTAssertTrue(
                FileManager.default.fileExists(atPath: url.path),
                "缺少 \(name)，覆盖安装或隔离属性清理会失效"
            )
            let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
            let perms = (attrs[.posixPermissions] as? NSNumber)?.intValue ?? 0
            // Installer 以 root 执行脚本，但缺读权限会导致执行失败
            XCTAssertEqual(perms & 0o400, 0o400, "\(name) 缺少属主读权限，Installer 无法执行")
            XCTAssertEqual(perms & 0o100, 0o100, "\(name) 缺少属主执行权限，Installer 无法执行")
        }
    }

    // MARK: - preinstall：覆盖安装的前提

    /// 覆盖安装必须整个删掉旧 bundle。
    ///
    /// Installer 按 BOM 覆盖文件，而 BOM 只描述新包内容，
    /// 旧版本独有的文件会残留，导致 codesign 报 sealed resource missing，
    /// 应用装完直接打不开。
    func testPreinstallRemovesOldBundle() {
        let body = script("preinstall")
        XCTAssertTrue(
            body.contains("rm -rf"),
            "preinstall 必须删除旧 bundle，否则覆盖安装会残留旧文件导致签名失效"
        )
        XCTAssertTrue(
            body.contains("/Applications/EasyLaunchPad.app"),
            "preinstall 必须作用于安装目标路径"
        )
    }

    /// 覆盖安装前要退出正在运行的实例。
    /// 旧进程占着 bundle，文件被替换后它仍在跑旧代码，
    /// 用户看到「装完了但行为没变」。
    func testPreinstallQuitsRunningInstance() {
        let body = script("preinstall")
        XCTAssertTrue(
            body.contains("pgrep") || body.contains("osascript"),
            "preinstall 必须退出正在运行的实例"
        )
    }

    // MARK: - postinstall：装完可用

    func testPostinstallStripsQuarantine() {
        let body = script("postinstall")
        XCTAssertTrue(
            body.contains("com.apple.quarantine"),
            "postinstall 必须清除隔离属性，否则 ad-hoc 签名的应用会被 Gatekeeper 拦"
        )
        XCTAssertTrue(body.contains("xattr"), "postinstall 应通过 xattr 清除")
    }

    /// 装完要校验签名，装坏了当场发现而不是等用户报错。
    func testPostinstallVerifiesSignature() {
        let body = script("postinstall")
        XCTAssertTrue(
            body.contains("codesign --verify"),
            "postinstall 必须校验签名完整性，覆盖安装残留会破坏签名"
        )
    }

    /// 脚本出错不能让安装整体失败：包已经落地，报错退出会留下
    /// 「安装失败但文件已在」的半成品状态。
    func testPostinstallDoesNotAbortInstall() {
        let body = script("postinstall")
        XCTAssertTrue(
            body.contains("exit 0"),
            "postinstall 结尾应 exit 0，避免非致命问题导致安装被判定失败"
        )
    }

    // MARK: - 打包脚本

    /// 打包脚本必须把 --scripts 传进去，并自检包内两个脚本都在。
    /// 参数写错时 pkgbuild 会静默只带一个脚本，覆盖安装就失去保障。
    func testBuildScriptPassesAndVerifiesScripts() {
        let url = repoRoot.appendingPathComponent("scripts/build-pkg.sh")
        let body = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        XCTAssertFalse(body.isEmpty, "缺少 build-pkg.sh")
        XCTAssertTrue(body.contains("--scripts"), "打包必须带 --scripts")
        XCTAssertTrue(body.contains("preinstall"), "打包脚本必须校验 preinstall 进包")
        XCTAssertTrue(body.contains("postinstall"), "打包脚本必须校验 postinstall 进包")
        XCTAssertTrue(body.contains("pkgutil --expand"), "应展开包自检脚本是否真的进去了")
    }
}
