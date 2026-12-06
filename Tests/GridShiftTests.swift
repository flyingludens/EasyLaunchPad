import XCTest
@testable import EasyLaunchPad

/// 让位位移：换位预览时，范围内的图块必须恰好挪一格，把位置让出来。
final class GridShiftTests: XCTestCase {
    private let geometry = GridGeometry(
        columns: 4,
        tileWidth: 140,
        tileHeight: 150,
        spacing: 20,
        origin: .zero
    )

    private func expectedShift(from: Int, to: Int, index: Int) -> CGSize {
        let current = geometry.slotCenter(index)
        let target = geometry.slotCenter(from < index && index <= to ? index - 1 : index + 1)
        return CGSize(width: target.x - current.x, height: target.y - current.y)
    }

    func testMovesRightShiftOneSlotLeft() {
        // 从 5 换到 7：6、7 各左移一格
        for index in [6, 7] {
            XCTAssertEqual(
                geometry.shift(forIndex: index, from: 5, to: 7),
                expectedShift(from: 5, to: 7, index: index),
                "index \(index) 应左移一格"
            )
        }
    }

    func testMovesLeftShiftOneSlotRight() {
        for index in [5, 6] {
            XCTAssertEqual(
                geometry.shift(forIndex: index, from: 7, to: 5),
                expectedShift(from: 7, to: 5, index: index),
                "index \(index) 应右移一格"
            )
        }
    }

    func testDraggedAndOutOfRangeItemsDoNotMove() {
        for index in [5, 8, 9, 0] {
            XCTAssertEqual(geometry.shift(forIndex: index, from: 5, to: 7), .zero)
        }
    }

    func testNoShiftWhenFromEqualsTo() {
        XCTAssertEqual(geometry.shift(forIndex: 3, from: 3, to: 3), .zero)
        XCTAssertEqual(geometry.shift(forIndex: 4, from: 3, to: 3), .zero)
    }

    /// 跨行也算一格：从第一行末列换到第二行首列，位移是一行高 + 三列宽的反向。
    func testCrossRowShiftIsOneSlotNotOneColumn() {
        let shift = geometry.shift(forIndex: 4, from: 3, to: 4)
        XCTAssertEqual(shift, expectedShift(from: 3, to: 4, index: 4))
        // 该图块要挪到上一行末列：横移三列、上移一行，不是简单的一列
        XCTAssertEqual(shift.width, geometry.cellWidth * 3)
        XCTAssertEqual(shift.height, -geometry.cellHeight)
    }

    /// 跨多格时范围内的每个图块都只挪一格，不会叠加。
    func testEveryItemInRangeShiftsExactlyOneSlot() {
        let from = 1
        let to = 9
        for index in (from + 1)...to {
            let shift = geometry.shift(forIndex: index, from: from, to: to)
            let step = CGSize(
                width: geometry.slotCenter(index - 1).x - geometry.slotCenter(index).x,
                height: geometry.slotCenter(index - 1).y - geometry.slotCenter(index).y
            )
            XCTAssertEqual(shift, step, "index \(index) 位移错误")
        }
    }

    /// 落点换算的不变量：重排之后「落点 + 位移」必须等于松手瞬间的视觉位置，
    /// 否则松手会先横向跳一下再落位。
    func testLandingOffsetKeepsVisualPosition() {
        let visual = CGPoint(x: 640, y: 320)
        let target = geometry.slotCenter(9)
        let landing = GridGeometry.landingOffset(visualCenter: visual, targetCenter: target)
        let restored = CGPoint(x: target.x + landing.width, y: target.y + landing.height)
        XCTAssertEqual(restored, visual)
    }

    /// 从旧槽位直接拿位移去配新槽位，差值正好是两槽位之差——
    /// 这正是「先偏左/右再落位」那个跳变的量。
    func testOldOffsetAgainstNewSlotShowsTheJump() {
        let visual = CGPoint(x: 640, y: 320)
        let oldSlot = geometry.slotCenter(5)
        let newSlot = geometry.slotCenter(9)
        let oldOffset = CGSize(width: visual.x - oldSlot.x, height: visual.y - oldSlot.y)
        let landing = GridGeometry.landingOffset(visualCenter: visual, targetCenter: newSlot)

        XCTAssertNotEqual(oldOffset, landing)
        XCTAssertEqual(
            landing.width - oldOffset.width,
            oldSlot.x - newSlot.x,
            "差值就是两槽位横坐标之差"
        )
    }
}
