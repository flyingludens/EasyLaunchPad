import AppKit
import XCTest
@testable import EasyLaunchPad

/// 新装应用在 bundle 未写完时，NSWorkspace 只给带禁用标记的通用占位图。
/// 这类图标必须被识别出来、不能进缓存，否则安装完成后永远显示占位图。
final class IconStorePlaceholderTests: XCTestCase {
    private func makeIncompleteAppBundle() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("IconStoreTests-\(UUID().uuidString).app")
        let contents = root.appendingPathComponent("Contents")
        let macOS = contents.appendingPathComponent("MacOS")
        try FileManager.default.createDirectory(at: macOS, withIntermediateDirectories: true)
        let executable = macOS.appendingPathComponent("Probe")
        FileManager.default.createFile(atPath: executable.path, contents: Data("#!/bin/sh\n".utf8))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)
        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
        <key>CFBundleIdentifier</key><string>test.iconstore.\(UUID().uuidString)</string>
        <key>CFBundleName</key><string>Probe</string>
        <key>CFBundleExecutable</key><string>Probe</string>
        <key>CFBundlePackageType</key><string>APPL</string>
        </dict></plist>
        """
        try Data(plist.utf8).write(to: contents.appendingPathComponent("Info.plist"))
        return root
    }

    @MainActor
    func testIncompleteAppIconIsPlaceholderAndNotCached() async throws {
        let bundleURL = try makeIncompleteAppBundle()
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let systemImage = NSWorkspace.shared.icon(forFile: bundleURL.path)
        XCTAssertTrue(
            IconStore.isGenericPlaceholder(systemImage),
            "未完成 bundle 的系统图标应识别为通用禁用占位图"
        )

        let first = await IconStore.shared.loadIcon(for: bundleURL)
        XCTAssertTrue(first.isPlaceholder)
        let second = await IconStore.shared.loadIcon(for: bundleURL)
        XCTAssertTrue(second.isPlaceholder, "占位图不应被当成成功结果缓存后直接返回")
        XCTAssertFalse(first.image === second.image, "占位图不应写入缓存，否则重试只会拿回旧占位图")
    }

    @MainActor
    func testRealAppIconIsNotPlaceholder() async throws {
        let calculator = URL(fileURLWithPath: "/System/Applications/Calculator.app")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: calculator.path))

        let result = await IconStore.shared.loadIcon(for: calculator)
        XCTAssertFalse(result.isPlaceholder, "真实应用图标不能被误判为占位图")
        let cached = await IconStore.shared.icon(for: calculator)
        XCTAssertTrue(cached === result.image, "真实图标应进入缓存，避免重复查 LaunchServices")
    }
}
