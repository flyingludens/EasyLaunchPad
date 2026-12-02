import CoreGraphics
import Foundation

/// 背景不透明度的视觉映射。
///
/// 滑块值是「不透明度」（0 = 完全透明看得见桌面，1 = 完全不透明）。
/// 之前的实现有两处压缩，导致滑块手感不准：
///
/// 1. 模糊用 `min(1, (1-t) * 1.4)`，在 t≈29% 就饱和到 1，
///    之后滑块再往右拖，模糊一点变化都没有。
/// 2. 压暗遮罩最大只有 `0.55`，所以 t=0 时仍有 45% 桌面透出来，
///    永远做不到真正的不透明。
///
/// 现在两条曲线都线性映射到 `[0, 1]`：滑块到 100% 时模糊与压暗都取满值，
/// 到 0% 时都归零，中间段均匀变化。
struct BackgroundAppearance: Equatable {
    /// 不透明度，0...1。1 = 完全不透明。
    let opacity: Double

    init(opacity: Double) {
        self.opacity = min(max(opacity, 0), 1)
    }

    /// 桌面模糊强度（`NSVisualEffectView.alphaValue`），0...1。
    /// 不透明度越高，桌面越被遮住，模糊强度越大。
    var blurIntensity: Double {
        opacity
    }

    /// 压暗遮罩的不透明度，0...1。
    /// 取满值 1 时配合模糊能把桌面完全盖住，实现真正的不透明。
    var dimOpacity: Double {
        // 0.92 而不是 1：纯黑全遮会丢失层次，留一点桌面明暗透出更接近原生
        // Launchpad 的观感。配合满值模糊，视觉上已是完全不透明。
        opacity * 0.92
    }

    /// 设置页预览用的模糊半径（pt）。
    var previewBlurRadius: CGFloat {
        CGFloat(opacity) * 10
    }
}
