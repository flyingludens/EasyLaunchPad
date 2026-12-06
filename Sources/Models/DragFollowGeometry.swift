import CoreGraphics

/// 拖动中图块的跟随几何。
///
/// 约束只有一条：**视觉位置只由指针决定，与槽位无关**。换位时槽位中心会变，
/// 跟随偏移必须同量反向变，相减之后图块才钉在指针上。
///
/// 这里的计算每帧都在 `body` 里做一遍（纯函数），而不是在
/// `onChange(of: slotCenter)` 里写状态：写状态要等下一帧才生效，
/// 换位那一帧就会露出一帧错位。
struct DragFollowGeometry: Equatable {
    /// 抓取瞬间「图块中心 − 指针」，拖动全程不变。
    let grabOffset: CGSize

    init(startPointer: CGPoint, tileCenter: CGPoint) {
        grabOffset = CGSize(
            width: tileCenter.x - startPointer.x,
            height: tileCenter.y - startPointer.y
        )
    }

    /// 图块中心在页面坐标里的位置：指针 + 抓取偏移。槽位不参与。
    func visualCenter(pointer: CGPoint) -> CGPoint {
        CGPoint(x: pointer.x + grabOffset.width, y: pointer.y + grabOffset.height)
    }

    /// 相对当前布局位置的偏移量：视觉中心 − 槽位中心。
    func offset(pointer: CGPoint, slotCenter: CGPoint) -> CGSize {
        let center = visualCenter(pointer: pointer)
        return CGSize(width: center.x - slotCenter.x, height: center.y - slotCenter.y)
    }
}
