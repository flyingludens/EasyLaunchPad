import CoreGraphics
import Foundation

/// 图块的命中几何：图标方框与名称文本的并集。
///
/// 为什么单独拆出来：图块（tileWidth × tileHeight）比「图标 + 名称」的并集更大，
/// 图标左右各留 (tileWidth - iconPoint) / 2、图标上方与名称下方也有空白。
/// 之前整块图块都是命中区，点在图块留白处（尤其是相邻图块之间的缝隙）
/// 也会打开应用。命中区收紧到本体，只外扩 `hitTolerance` 保证手感。
///
/// 这里只做纯几何，不依赖 SwiftUI，便于单元测试。
struct IconHitGeometry: Equatable {
    let iconPoint: CGFloat
    let nameWidth: CGFloat
    let nameSpacing: CGFloat
    let nameHeight: CGFloat
    let cornerRadius: CGFloat
    let tolerance: CGFloat

    init(size: IconSizeLevel) {
        iconPoint = size.iconPoint
        nameWidth = size.nameWidth
        nameSpacing = size.nameSpacing
        nameHeight = size.nameHeight
        cornerRadius = size.iconCornerRadius
        tolerance = size.hitTolerance
    }

    /// 图标方框（图块内水平居中，与 VStack 布局一致）。
    func iconRect(in rect: CGRect) -> CGRect {
        let contentHeight = iconPoint + nameSpacing + nameHeight
        let top = rect.midY - contentHeight / 2
        return CGRect(
            x: rect.midX - iconPoint / 2,
            y: top,
            width: iconPoint,
            height: iconPoint
        )
    }

    /// 名称文本方框。
    func nameRect(in rect: CGRect) -> CGRect {
        let contentHeight = iconPoint + nameSpacing + nameHeight
        let top = rect.midY - contentHeight / 2
        return CGRect(
            x: rect.midX - nameWidth / 2,
            y: top + iconPoint + nameSpacing,
            width: nameWidth,
            height: nameHeight
        )
    }

    /// 图标与名称之间的连接带。
    ///
    /// 图标底边到名称顶边有 `nameSpacing` 的间距。不补这一段时，
    /// 点在图标正下方几像素的「视觉上仍属于这个图标」的位置会没反应，
    /// 手感出现断层。连接带只取图标宽度，不会把两侧留白带回来。
    func bridgeRect(in rect: CGRect) -> CGRect {
        let icon = iconRect(in: rect)
        let name = nameRect(in: rect)
        return CGRect(
            x: rect.midX - iconPoint / 2,
            y: icon.maxY,
            width: iconPoint,
            height: max(0, name.minY - icon.maxY)
        )
    }

    /// 命中判定：落在图标、名称或两者之间的连接带内才算命中。
    /// 三块都外扩 `tolerance`，保证边界连续、无死区。
    func hitTest(_ point: CGPoint, in rect: CGRect) -> Bool {
        let expanded = { (r: CGRect) in r.insetBy(dx: -tolerance, dy: -tolerance) }
        return expanded(iconRect(in: rect)).contains(point)
            || expanded(nameRect(in: rect)).contains(point)
            || expanded(bridgeRect(in: rect)).contains(point)
    }
}
