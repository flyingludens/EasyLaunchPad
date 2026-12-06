import XCTest
@testable import EasyLaunchPad

/// 拖动跟随几何。用户可见的约束：**换位不能把图标从指针下面拽走**。
final class DragFollowGeometryTests: XCTestCase {
    private let startPointer = CGPoint(x: 300, y: 400)

    func testGrabAtCenterMapsPointerToCenter() {
        let geometry = DragFollowGeometry(startPointer: startPointer, tileCenter: startPointer)
        XCTAssertEqual(geometry.grabOffset, .zero)
        XCTAssertEqual(geometry.visualCenter(pointer: CGPoint(x: 640, y: 480)), CGPoint(x: 640, y: 480))
    }

    func testGrabOffsetKeepsGrabbedPointUnderFinger() {
        // 抓在图块中心右下方 20pt 处
        let tileCenter = CGPoint(x: 280, y: 380)
        let geometry = DragFollowGeometry(startPointer: startPointer, tileCenter: tileCenter)
        XCTAssertEqual(geometry.grabOffset, CGSize(width: -20, height: -20))

        // 指针回到抓取点：图块中心回到原来的位置
        XCTAssertEqual(geometry.visualCenter(pointer: startPointer), tileCenter)
        // 指针平移，图块同步平移同样的距离
        let moved = CGPoint(x: startPointer.x + 45, y: startPointer.y - 17)
        XCTAssertEqual(geometry.visualCenter(pointer: moved), CGPoint(x: 325, y: 363))
    }

    /// 这条是换位预览不抖的根：槽位换了，视觉中心必须原地不动，
    /// 偏移量恰好反向补偿槽位的位移。
    func testSlotChangeDoesNotMoveVisualCenter() {
        let geometry = DragFollowGeometry(startPointer: startPointer, tileCenter: CGPoint(x: 320, y: 420))
        let pointer = CGPoint(x: 520, y: 460)
        let oldSlot = CGPoint(x: 320, y: 420)
        let newSlot = CGPoint(x: 480, y: 420)

        let oldOffset = geometry.offset(pointer: pointer, slotCenter: oldSlot)
        let newOffset = geometry.offset(pointer: pointer, slotCenter: newSlot)

        let oldRendered = CGPoint(x: oldSlot.x + oldOffset.width, y: oldSlot.y + oldOffset.height)
        let newRendered = CGPoint(x: newSlot.x + newOffset.width, y: newSlot.y + newOffset.height)
        XCTAssertEqual(oldRendered, newRendered)

        // 补偿量与槽位位移等量反向：槽位右移 160，偏移就左移 160
        XCTAssertEqual(newOffset.width - oldOffset.width, -(newSlot.x - oldSlot.x))
        XCTAssertEqual(newOffset.height - oldOffset.height, -(newSlot.y - oldSlot.y))
    }

    func testOffsetIsVisualCenterMinusSlotCenter() {
        let geometry = DragFollowGeometry(startPointer: startPointer, tileCenter: CGPoint(x: 100, y: 100))
        let pointer = CGPoint(x: 10, y: 20)
        let slot = CGPoint(x: 300, y: 400)
        let offset = geometry.offset(pointer: pointer, slotCenter: slot)
        let center = geometry.visualCenter(pointer: pointer)
        XCTAssertEqual(offset.width, center.x - slot.x)
        XCTAssertEqual(offset.height, center.y - slot.y)
    }
}
