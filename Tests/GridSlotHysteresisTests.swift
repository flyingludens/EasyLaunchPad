import XCTest
@testable import EasyLaunchPad

/// 换位判定的灵敏度。用户可见的约束：图标没真正移动到目标位置时，列表不该动。
final class GridSlotHysteresisTests: XCTestCase {
    private let geometry = GridGeometry(
        columns: 4,
        tileWidth: 140,
        tileHeight: 150,
        spacing: 20,
        origin: .zero
    )

    private func center(of index: Int) -> CGPoint {
        geometry.slotCenter(index)
    }

    func testNoChangeWhenCenterSitsInItsOwnSlot() {
        for index in 0..<8 {
            XCTAssertNil(
                geometry.targetSlot(from: index, center: center(of: index), maxSlots: 8),
                "槽位 \(index) 的中心不应触发换位"
            )
        }
    }

    /// 只是刚过半个格还不够：要越过「半格 + 余量」，图标已明显压在目标格上才换。
    func testHalfCellIsNotEnough() {
        let origin = center(of: 5)  // 第 1 行第 1 列，四周都有邻居
        let justPastHalf = CGPoint(
            x: origin.x + geometry.cellWidth / 2 - 1,
            y: origin.y + geometry.cellHeight / 2 - 1
        )
        XCTAssertNil(geometry.targetSlot(from: 5, center: justPastHalf, maxSlots: 12))
    }

    func testBeyondHalfCellPlusMarginMovesRight() {
        let origin = center(of: 5)
        let past = CGPoint(
            x: origin.x + geometry.cellWidth / 2 + 13,
            y: origin.y
        )
        XCTAssertEqual(geometry.targetSlot(from: 5, center: past, maxSlots: 12), 6)
    }

    func testBeyondHalfCellPlusMarginMovesLeft() {
        let origin = center(of: 5)
        let past = CGPoint(
            x: origin.x - geometry.cellWidth / 2 - 13,
            y: origin.y
        )
        XCTAssertEqual(geometry.targetSlot(from: 5, center: past, maxSlots: 12), 4)
    }

    func testDiagonalMoveAdvancesRowAndColumn() {
        let origin = center(of: 5)
        let past = CGPoint(
            x: origin.x + geometry.cellWidth / 2 + 13,
            y: origin.y + geometry.cellHeight / 2 + 13
        )
        XCTAssertEqual(geometry.targetSlot(from: 5, center: past, maxSlots: 12), 10)
    }

    /// 往回拖要走同样的距离才退回，不能一过界就抖回去。
    func testReturningNeedsTheSameDistance() {
        let origin = center(of: 6)
        let slightlyBack = CGPoint(
            x: origin.x - geometry.cellWidth / 2 + 1,
            y: origin.y
        )
        XCTAssertNil(geometry.targetSlot(from: 6, center: slightlyBack, maxSlots: 12))
    }

    func testClampsAtRowAndColumnEdges() {
        let origin = center(of: 3)  // 第 0 行最后一列
        let farRight = CGPoint(x: origin.x + 1000, y: origin.y)
        XCTAssertNil(geometry.targetSlot(from: 3, center: farRight, maxSlots: 12))
    }

    func testRespectsLastPageShortfall() {
        let origin = center(of: 0)
        let past = CGPoint(x: origin.x + geometry.cellWidth / 2 + 13, y: origin.y)
        // 这一页只有 1 个位置：不能换到不存在的槽位
        XCTAssertNil(geometry.targetSlot(from: 0, center: past, maxSlots: 1))
    }

    func testEmptyPageIsSafe() {
        XCTAssertNil(geometry.targetSlot(from: 0, center: .zero, maxSlots: 0))
    }
}
