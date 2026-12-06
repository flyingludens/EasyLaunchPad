import XCTest
@testable import EasyLaunchPad

/// 拖拽浮层的几何。用户可见的约束只有一条：图标始终贴在指针下，
/// 换位与否都不影响它——所以断言都围绕「指针移动多少，图标移动多少」。
final class DragOverlayGeometryTests: XCTestCase {
    func testGrabAtCenterFollowsPointerExactly() {
        let pointer = CGPoint(x: 300, y: 400)
        let geometry = DragOverlayGeometry(pointer: pointer, tileCenter: pointer)
        XCTAssertEqual(geometry.grabOffset, .zero)
        XCTAssertEqual(geometry.center(at: CGPoint(x: 512, y: 128)), CGPoint(x: 512, y: 128))
    }

    func testOffCenterGrabKeepsOffset() {
        let tileCenter = CGPoint(x: 300, y: 400)
        let pointer = CGPoint(x: 280, y: 380)  // 抓在左上角附近
        let geometry = DragOverlayGeometry(pointer: pointer, tileCenter: tileCenter)
        XCTAssertEqual(geometry.grabOffset, CGSize(width: 20, height: 20))

        // 指针回到抓取点：图标应回到原来的中心，而不是跳到指针上
        XCTAssertEqual(geometry.center(at: pointer), tileCenter)

        // 指针移动 (dx, dy)：图标同步平移同样距离
        XCTAssertEqual(
            geometry.center(at: CGPoint(x: pointer.x + 37, y: pointer.y - 12)),
            CGPoint(x: tileCenter.x + 37, y: tileCenter.y - 12)
        )
    }

    func testTopLeftOffsetCentersTile() {
        let size = CGSize(width: 140, height: 150)
        let center = CGPoint(x: 200, y: 300)
        let offset = DragOverlayGeometry.topLeftOffset(forCenter: center, tileSize: size)
        XCTAssertEqual(offset, CGSize(width: 130, height: 225))
        // 偏移 + 半尺寸 = 指针所见中心
        XCTAssertEqual(offset.width + size.width / 2, center.x)
        XCTAssertEqual(offset.height + size.height / 2, center.y)
    }
}
