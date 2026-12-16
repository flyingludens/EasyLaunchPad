import AppKit
import XCTest
@testable import EasyLaunchPad

/// 样式迁移的令牌锚点：色板 / 形状 / 字阶 / 桌面密度必须与 md-fang 标准一致。
final class MaterialTokensTests: XCTestCase {
    private func hex(_ color: NSColor) -> String {
        guard let srgb = color.usingColorSpace(.sRGB) else { return "invalid" }
        let red = Int((srgb.redComponent * 255).rounded())
        let green = Int((srgb.greenComponent * 255).rounded())
        let blue = Int((srgb.blueComponent * 255).rounded())
        return String(format: "#%02x%02x%02x", red, green, blue)
    }

    func testMdColorRolesMatchNeutralDarkStandard() {
        XCTAssertEqual(hex(Md.Color.primary), "#c6c6c6")
        XCTAssertEqual(hex(Md.Color.onPrimary), "#1a1a1a")
        XCTAssertEqual(hex(Md.Color.surface), "#000000")
        XCTAssertEqual(hex(Md.Color.onSurface), "#f2f2f3")
        XCTAssertEqual(hex(Md.Color.onSurfaceVariant), "#b8b8bd")
        XCTAssertEqual(hex(Md.Color.surfaceContainerLow), "#1c1c1e")
        XCTAssertEqual(hex(Md.Color.surfaceContainerHigh), "#2c2c2e")
        XCTAssertEqual(hex(Md.Color.outline), "#8a8a8a")
        XCTAssertEqual(hex(Md.Color.outlineVariant), "#4a4a4a")
        XCTAssertEqual(hex(Md.Color.error), "#ec1313")
        XCTAssertEqual(hex(Md.Color.secondaryContainer), "#474747")
    }

    func testSemanticExtrasMatchColorExtras() {
        XCTAssertEqual(hex(AppKitTheme.Semantic.positive), "#2ea043")
        XCTAssertEqual(hex(AppKitTheme.Semantic.dangerDim), "#a61f1f")
    }

    func testShapeScaleMatchesMdStandard() {
        XCTAssertEqual(Md.Shape.extraSmall, 4)
        XCTAssertEqual(Md.Shape.small, 8)
        XCTAssertEqual(Md.Shape.medium, 12)
        XCTAssertEqual(Md.Shape.large, 16)
        XCTAssertEqual(Md.Shape.extraLarge, 28)
        XCTAssertEqual(Md.Shape.full, 9999)
    }

    func testTypescaleMatchesDesktopStandard() {
        XCTAssertEqual(Md.Typescale.bodyMedium.px, 13)
        XCTAssertEqual(Md.Typescale.bodyMedium.linePx, 18)
        XCTAssertEqual(Md.Typescale.bodyMedium.weight, .regular)
        XCTAssertEqual(Md.Typescale.labelLarge.px, 13)
        XCTAssertEqual(Md.Typescale.labelLarge.weight, .medium)
        XCTAssertEqual(Md.Typescale.labelMedium.px, 11)
        XCTAssertEqual(Md.Typescale.titleMedium.px, 15)
        XCTAssertEqual(Md.Typescale.titleLarge.px, 22)
    }

    func testDesktopDensityLayoutTokens() {
        XCTAssertEqual(Fd.Layout.settingsRowHeight, 32)
        XCTAssertEqual(Fd.Layout.menuItemHeight, 32)
        XCTAssertEqual(Fd.Layout.buttonHeight, 36)
        XCTAssertEqual(Fd.Layout.fieldHeight, 40)
        XCTAssertEqual(Fd.Layout.segmentedHeight, 28)
        XCTAssertEqual(Fd.Layout.listItemHeight, 48)
        XCTAssertEqual(Fd.Layout.hairline, 0.5)
        XCTAssertEqual(Fd.Layout.windowPadding, 24)
        XCTAssertEqual(Fd.Layout.sectionGap, 20)
    }

    func testThemeAliasesReadTokens() {
        XCTAssertEqual(SwiftUITheme.Layout.cardCorner, Md.Shape.medium)
        XCTAssertEqual(SwiftUITheme.Layout.rowMinHeight, Fd.Layout.settingsRowHeight)
        XCTAssertEqual(SwiftUITheme.Layout.menuItemCorner, Md.Shape.extraSmall)
        XCTAssertEqual(SwiftUITheme.Layout.searchFieldHeight, Fd.Layout.buttonHeight)
        XCTAssertEqual(LaunchpadLayoutMetrics.searchBarHeight, Fd.Layout.buttonHeight)
    }
}
