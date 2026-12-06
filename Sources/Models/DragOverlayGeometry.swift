import CoreGraphics

/// 拖拽浮层的几何：被拖图块的视觉副本钉在指针上。
///
/// 为什么需要它：图块留在网格里就会跟着列表换位一起动画，观感上变成
/// 「两个图标互换位置」。拖动中的图块因此脱离布局，只按「指针位置 + 抓取偏移」
/// 摆放；其余图块照旧由网格动画补位。这里只放纯计算，便于断言。
struct DragOverlayGeometry: Equatable {
    /// 抓取瞬间指针到图块中心的偏移，拖动全程保持不变——抓哪算哪。
    let grabOffset: CGSize

    init(pointer: CGPoint, tileCenter: CGPoint) {
        grabOffset = CGSize(width: tileCenter.x - pointer.x, height: tileCenter.y - pointer.y)
    }

    /// 指针移动到任意位置后，图块中心应该在哪。
    func center(at pointer: CGPoint) -> CGPoint {
        CGPoint(x: pointer.x + grabOffset.width, y: pointer.y + grabOffset.height)
    }

    /// 以左上角为锚点摆放时需要的偏移（ZStack 默认左上对齐，省一次居中换算）。
    static func topLeftOffset(forCenter center: CGPoint, tileSize: CGSize) -> CGSize {
        CGSize(
            width: center.x - tileSize.width / 2,
            height: center.y - tileSize.height / 2
        )
    }

    func topLeftOffset(forCenter center: CGPoint, tileSize: CGSize) -> CGSize {
        Self.topLeftOffset(forCenter: center, tileSize: tileSize)
    }
}
