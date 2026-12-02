import XCTest
@testable import EasyLaunchPad

final class GridLayoutTests: XCTestCase {
    func testLayoutColumnsAndRows() {
        let layout = GridLayout.layout(for: CGSize(width: 1400, height: 900))
        XCTAssertEqual(layout.columns, 7)
        XCTAssertEqual(layout.rows, 4)
        XCTAssertEqual(layout.perPage, 28)
    }

    func testLayoutLargeScreen() {
        // 2048x1152 屏（含搜索栏/圆点预留区）
        let layout = GridLayout.layout(for: CGSize(width: 2048, height: 1032))
        XCTAssertEqual(layout.columns, 11)
        XCTAssertEqual(layout.rows, 5)
        XCTAssertEqual(layout.perPage, 55)
    }

    func testLayoutMinimumOne() {
        let layout = GridLayout.layout(for: CGSize(width: 50, height: 50))
        XCTAssertEqual(layout.columns, 1)
        XCTAssertEqual(layout.rows, 1)
    }

    func testPagesEmpty() {
        let layout = GridLayout(columns: 4, rows: 3)
        XCTAssertEqual(layout.pages([Int]()).count, 0)
    }

    func testPagesExactMultiple() {
        let layout = GridLayout(columns: 2, rows: 2)
        XCTAssertEqual(layout.pages(Array(0..<8)).map(\.count), [4, 4])
    }

    func testPagesPartialLastPage() {
        let layout = GridLayout(columns: 2, rows: 2)
        let pages = layout.pages(Array(0..<10))
        XCTAssertEqual(pages.count, 3)
        XCTAssertEqual(pages.map(\.count), [4, 4, 2])
    }

    func testPageCountsMatchesPages() {
        let layout = GridLayout(columns: 3, rows: 2)
        XCTAssertEqual(layout.pageCounts(Array(0..<7)), [6, 1])
    }

    func testMultiPageWithExtraLargeLevel() {
        // 30 个应用 + 特大图标（每页 8x3=24）→ 2 页
        let layout = GridLayout.layout(
            for: CGSize(width: 2048, height: 1032),
            itemWidth: IconSizeLevel.extraLarge.gridItemWidth,
            itemHeight: IconSizeLevel.extraLarge.gridItemHeight
        )
        XCTAssertEqual(layout.perPage, 24)
        let pages = layout.pages(Array(0..<30))
        XCTAssertEqual(pages.count, 2)
        XCTAssertEqual(pages.map(\.count), [24, 6])
    }

    // MARK: - 行数必须按网格实际可用高度推算

    /// 回归：小图标在 1440×900 屏上，最后一行图标名被切掉一半。
    ///
    /// 直接测 `LaunchpadLayoutMetrics.gridLayout`——控制器就是调它。
    /// 之前把断言写在测试里自己算高度，回退控制器代码测试照样通过，
    /// 等于没守住这个 bug。
    func testSmallLevelRowsFitOn1440x900() {
        let level = IconSizeLevel.small
        let layout = LaunchpadLayoutMetrics.gridLayout(
            forWindowSize: CGSize(width: 1440, height: 900),
            level: level
        )
        let content = LaunchpadLayoutMetrics.contentHeight(for: layout, level: level)
        let available = LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: 900)
        XCTAssertLessThanOrEqual(
            content, available,
            "小图标排了 \(layout.rows) 行，内容 \(content)pt 超出可用 \(available)pt，最后一行会被裁掉"
        )
    }

    /// 四个尺寸在常见分辨率上都不能溢出。
    func testAllLevelsFitOnCommonResolutions() {
        let screens: [(String, CGFloat, CGFloat)] = [
            ("1440x900", 1440, 900),
            ("1512x982", 1512, 982),
            ("1728x1117", 1728, 1117),
            ("1920x1080", 1920, 1080),
            ("2560x1440", 2560, 1440),
        ]
        for level in IconSizeLevel.allCases {
            for (name, w, h) in screens {
                let layout = LaunchpadLayoutMetrics.gridLayout(
                    forWindowSize: CGSize(width: w, height: h),
                    level: level
                )
                let content = LaunchpadLayoutMetrics.contentHeight(for: layout, level: level)
                let available = LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: h)
                XCTAssertLessThanOrEqual(
                    content, available,
                    "\(level.title) 在 \(name) 上溢出：\(layout.rows) 行需 \(content)pt，可用 \(available)pt"
                )
                XCTAssertGreaterThanOrEqual(layout.rows, 1)
            }
        }
    }

    /// 用旧的错误公式（窗口高度 - 120）会算出行数过多，
    /// 这条确保本测试确实能抓到那个 bug，而不是恒真。
    func testOldWrongFormulaWouldOverflow() {
        let level = IconSizeLevel.small
        let wrongLayout = GridLayout.layout(
            for: CGSize(width: 1440, height: 900 - 120),
            itemWidth: level.gridItemWidth,
            itemHeight: level.gridItemHeight
        )
        let content = LaunchpadLayoutMetrics.contentHeight(for: wrongLayout, level: level)
        let available = LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: 900)
        XCTAssertGreaterThan(
            content, available,
            "旧公式应当溢出，否则这条回归测试失去意义"
        )
    }

    /// 固定占位高度必须与视图里实际用的常量一致。
    /// 这条守住「两处各写各的」这个根因：任一处改了另一处没跟上就会失败。
    func testFixedChromeHeightMatchesViewConstants() {
        let expected = LaunchpadLayoutMetrics.searchTopPadding
            + LaunchpadLayoutMetrics.searchBarHeight
            + LaunchpadLayoutMetrics.gridTopSpacing
            + LaunchpadLayoutMetrics.gridBottomSpacing
        XCTAssertEqual(LaunchpadLayoutMetrics.fixedChromeHeight, expected)
        XCTAssertEqual(LaunchpadLayoutMetrics.fixedChromeHeight, 242)
    }

    /// 可用高度不能为负（极小窗口时）。
    func testGridAvailableHeightNeverNegative() {
        XCTAssertEqual(LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: 0), 0)
        XCTAssertEqual(LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: 100), 0)
        XCTAssertEqual(LaunchpadLayoutMetrics.gridAvailableHeight(forWindowHeight: 900), 658)
    }

}

final class GridNavigationTests: XCTestCase {
    private let pageCounts = [6, 6, 3] // 3x2 pages
    private let columns = 3

    func testLeftWithinPage() {
        let s = GridNavigation.move(.left, from: GridSelection(pageIndex: 0, itemIndex: 2), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 1))
    }

    func testLeftWrapsToPreviousPageEnd() {
        let s = GridNavigation.move(.left, from: GridSelection(pageIndex: 1, itemIndex: 0), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 5))
    }

    func testLeftStaysOnFirstPage() {
        let s = GridNavigation.move(.left, from: GridSelection(pageIndex: 0, itemIndex: 0), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 0))
    }

    func testRightWithinPage() {
        let s = GridNavigation.move(.right, from: GridSelection(pageIndex: 0, itemIndex: 4), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 5))
    }

    func testRightWrapsToNextPageStart() {
        let s = GridNavigation.move(.right, from: GridSelection(pageIndex: 0, itemIndex: 5), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 1, itemIndex: 0))
    }

    func testRightStaysOnLastPage() {
        let s = GridNavigation.move(.right, from: GridSelection(pageIndex: 2, itemIndex: 2), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 2, itemIndex: 2))
    }

    func testUpWithinPage() {
        let s = GridNavigation.move(.up, from: GridSelection(pageIndex: 1, itemIndex: 4), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 1, itemIndex: 1))
    }

    func testUpFromTopRowGoesToPreviousPageBottomRowSameColumn() {
        let s = GridNavigation.move(.up, from: GridSelection(pageIndex: 1, itemIndex: 1), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 4))
    }

    func testUpFromPartialPageGoesToPreviousPageBottomRowSameColumn() {
        // last page has 3 items (one row); item 1 is row 0 col 1, moving up goes to previous page row 1 col 1 = item 4
        let s = GridNavigation.move(.up, from: GridSelection(pageIndex: 2, itemIndex: 1), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 1, itemIndex: 4))
    }

    func testUpFromFirstRowOfFirstPageStays() {
        let s = GridNavigation.move(.up, from: GridSelection(pageIndex: 0, itemIndex: 0), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 0))
    }

    func testDownWithinPage() {
        let s = GridNavigation.move(.down, from: GridSelection(pageIndex: 0, itemIndex: 1), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 0, itemIndex: 4))
    }

    func testDownFromBottomRowGoesToNextPageTopRowSameColumn() {
        let s = GridNavigation.move(.down, from: GridSelection(pageIndex: 0, itemIndex: 4), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 1, itemIndex: 1))
    }

    func testDownMovesWithinPageFirst() {
        // middle page has 2 full rows; item 1 (row 0 col 1) moves down to item 4 (row 1 col 1), stays on page
        let s = GridNavigation.move(.down, from: GridSelection(pageIndex: 1, itemIndex: 1), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 1, itemIndex: 4))
    }

    func testDownFromLastPageStays() {
        let s = GridNavigation.move(.down, from: GridSelection(pageIndex: 2, itemIndex: 2), pageCounts: pageCounts, columns: columns)
        XCTAssertEqual(s, GridSelection(pageIndex: 2, itemIndex: 2))
    }

    func testClamp() {
        XCTAssertEqual(GridNavigation.clamp(GridSelection(pageIndex: 9, itemIndex: 9), pageCounts: pageCounts), GridSelection(pageIndex: 2, itemIndex: 2))
        XCTAssertEqual(GridNavigation.clamp(GridSelection(pageIndex: 0, itemIndex: -1), pageCounts: pageCounts), GridSelection(pageIndex: 0, itemIndex: 0))
        XCTAssertEqual(GridNavigation.clamp(.zero, pageCounts: []), .zero)
    }

    func testPage() {
        XCTAssertEqual(GridNavigation.page(1, pageCounts: pageCounts), GridSelection(pageIndex: 1, itemIndex: 0))
        XCTAssertEqual(GridNavigation.page(99, pageCounts: pageCounts), GridSelection(pageIndex: 2, itemIndex: 0))
    }
}

final class GridGeometryTests: XCTestCase {
    // origin(20,10)，图块 100x150，间距 32，4 列
    private let geo = GridGeometry(
        columns: 4,
        tileWidth: 100,
        tileHeight: 150,
        spacing: 32,
        origin: CGPoint(x: 20, y: 10)
    )

    func testSlotCenterFirstItem() {
        XCTAssertEqual(geo.slotCenter(0), CGPoint(x: 70, y: 85))
    }

    func testSlotCenterSecondRowSecondColumn() {
        // index 5 → col 1, row 1
        let center = geo.slotCenter(5)
        XCTAssertEqual(center.x, 20 + 132 + 50, accuracy: 0.001)
        XCTAssertEqual(center.y, 10 + 182 + 75, accuracy: 0.001)
    }

    func testSlotIndexRoundTrip() {
        let center = geo.slotCenter(5)
        XCTAssertEqual(geo.slotIndex(at: center, maxSlots: 12), 5)
    }

    func testSlotIndexClampsBeyondLastItem() {
        // 远超网格范围的点收敛到最后一个合法槽位
        XCTAssertEqual(geo.slotIndex(at: CGPoint(x: 1000, y: 900), maxSlots: 8), 7)
    }

    func testSlotIndexClampsNegativeToZero() {
        XCTAssertEqual(geo.slotIndex(at: CGPoint(x: -50, y: -50), maxSlots: 8), 0)
    }

    func testSlotIndexNilForEmptyGrid() {
        XCTAssertNil(geo.slotIndex(at: .zero, maxSlots: 0))
    }
}
