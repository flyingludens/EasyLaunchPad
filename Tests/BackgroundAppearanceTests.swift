import XCTest
@testable import EasyLaunchPad

/// 背景不透明度映射的回归测试。
///
/// 对应缺陷：
/// 1. 模糊用 `min(1, (1-t) * 1.4)`，在 t≈29% 就饱和，之后滑块失效。
/// 2. 压暗遮罩最大只有 `0.55`，t=0 时仍有 45% 桌面透出，永远不透明。
/// 用户感受是「65% 就已经全透明了」。
final class BackgroundAppearanceTests: XCTestCase {

    /// 完全不透明时，模糊与压暗都必须取满值——否则桌面会透出来。
    func testFullyOpaqueHidesDesktop() {
        let appearance = BackgroundAppearance(opacity: 1)
        XCTAssertEqual(appearance.blurIntensity, 1, accuracy: 0.0001,
                       "不透明度 100% 时模糊必须满值")
        XCTAssertGreaterThanOrEqual(appearance.dimOpacity, 0.9,
                                    "不透明度 100% 时压暗必须足够强，否则桌面仍可见")
    }

    /// 完全透明时两者都归零，桌面原样可见。
    func testFullyTransparentShowsDesktop() {
        let appearance = BackgroundAppearance(opacity: 0)
        XCTAssertEqual(appearance.blurIntensity, 0, accuracy: 0.0001)
        XCTAssertEqual(appearance.dimOpacity, 0, accuracy: 0.0001)
    }

    /// 核心断言：滑块必须全程有效。
    /// 旧实现里模糊在 29% 就饱和，之后再拖滑块没有任何变化。
    func testSliderRemainsEffectiveAcrossFullRange() {
        let samples = stride(from: 0.0, through: 1.0, by: 0.05).map { BackgroundAppearance(opacity: $0) }
        for (a, b) in zip(samples, samples.dropFirst()) {
            XCTAssertGreaterThan(
                b.blurIntensity, a.blurIntensity,
                "模糊在 \(a.opacity) → \(b.opacity) 之间没有变化，滑块这一段是死区"
            )
            XCTAssertGreaterThan(
                b.dimOpacity, a.dimOpacity,
                "压暗在 \(a.opacity) → \(b.opacity) 之间没有变化，滑块这一段是死区"
            )
        }
    }

    /// 映射必须线性：中间值就是端点值的中点。
    /// 有压缩时中点会偏离，滑块手感与刻度不符。
    func testMappingIsLinear() {
        let mid = BackgroundAppearance(opacity: 0.5)
        XCTAssertEqual(mid.blurIntensity, 0.5, accuracy: 0.0001)
        XCTAssertEqual(mid.dimOpacity, 0.46, accuracy: 0.001)
    }

    /// 越界输入被钳制，不把 NaN 或负数带进渲染。
    func testOutOfRangeInputIsClamped() {
        XCTAssertEqual(BackgroundAppearance(opacity: 2).opacity, 1)
        XCTAssertEqual(BackgroundAppearance(opacity: -1).opacity, 0)
    }

    /// 设置页预览与实际渲染必须用同一条曲线，否则预览骗人。
    func testPreviewMatchesRendering() {
        for value in [0.0, 0.25, 0.5, 0.75, 1.0] {
            let appearance = BackgroundAppearance(opacity: value)
            XCTAssertEqual(appearance.previewBlurRadius,
                           CGFloat(appearance.blurIntensity) * 10,
                           accuracy: 0.0001,
                           "预览模糊半径必须由同一套映射推导")
        }
    }

    /// 旧行为对照：确认这条测试确实能抓到原缺陷。
    ///
    /// 旧公式 `min(1, (1 - t) * 1.4)` 的 t 是**透明度**。
    /// t ≤ 0.286 时模糊恒为 1：也就是「不透明度 ≥ 71.4%」这一段滑块完全无效。
    func testOldFormulaWouldSaturate() {
        func oldBlur(_ transparency: Double) -> Double { min(1, (1 - transparency) * 1.4) }

        // 旧公式下透明度 0.28 与 0.0（完全不透明）的模糊完全相同。
        // 饱和点是 t ≤ 1 - 1/1.4 ≈ 0.2857，即不透明度 ≥ 71.4% 这一段滑块无效。
        XCTAssertEqual(oldBlur(0.28), oldBlur(0), accuracy: 0.0001,
                       "旧公式在透明度 28% 时模糊已饱和，与完全不透明无区别")
        XCTAssertEqual(oldBlur(0.0), 1, accuracy: 0.0001,
                       "旧公式在不透明端模糊已到上限")

        // 新实现在同一段必须仍有区分
        let opaque = BackgroundAppearance(opacity: 1).blurIntensity
        let seventyPercent = BackgroundAppearance(opacity: 0.7).blurIntensity
        XCTAssertGreaterThan(opaque, seventyPercent,
                             "新实现下不透明度 70% 与 100% 必须可区分")
    }
}
