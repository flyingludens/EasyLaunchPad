import Foundation
import CoreGraphics

struct GridLayout: Equatable {
    let columns: Int
    let rows: Int

    var perPage: Int { columns * rows }

    static func layout(for size: CGSize, itemWidth: CGFloat = 176, itemHeight: CGFloat = 186) -> GridLayout {
        let cols = max(1, Int(floor(size.width / itemWidth)))
        let rows = max(1, Int(floor(size.height / itemHeight)))
        return GridLayout(columns: cols, rows: rows)
    }

    func pages<T>(_ items: [T]) -> [[T]] {
        guard perPage > 0, !items.isEmpty else { return [] }
        var result: [[T]] = []
        var start = 0
        while start < items.count {
            result.append(Array(items[start..<min(start + perPage, items.count)]))
            start += perPage
        }
        return result
    }

    func pageCounts<T>(_ items: [T]) -> [Int] {
        pages(items).map(\.count)
    }
}

/// 网格几何计算：图标拖拽换位时的命中测试与拖拽偏移。
/// 坐标均基于单个页面自身的坐标空间（各页布局一致）。
struct GridGeometry: Equatable {
    let columns: Int
    let tileWidth: CGFloat
    let tileHeight: CGFloat
    let spacing: CGFloat
    /// 网格内容首格原点（页面坐标空间内）。
    let origin: CGPoint

    var cellWidth: CGFloat { tileWidth + spacing }
    var cellHeight: CGFloat { tileHeight + spacing }

    /// 页内槽位索引 → 槽位中心点。
    func slotCenter(_ index: Int) -> CGPoint {
        let cols = max(1, columns)
        let col = index % cols
        let row = index / cols
        return CGPoint(
            x: origin.x + CGFloat(col) * cellWidth + tileWidth / 2,
            y: origin.y + CGFloat(row) * cellHeight + tileHeight / 2
        )
    }

    /// 松手时的位移换算：把「指针下的视觉位置」换成相对落点槽位中心的位移。
    ///
    /// 重排之后被拖图块的布局会移到落点，位移必须同步换成相对落点的值，
    /// 否则会先按旧槽位算出一个偏移量——画面上就是先横向跳一下再落位。
    static func landingOffset(visualCenter: CGPoint, targetCenter: CGPoint) -> CGSize {
        CGSize(
            width: visualCenter.x - targetCenter.x,
            height: visualCenter.y - targetCenter.y
        )
    }

    /// 让位位移：换位预览时，`from` 与 `to` 之间的图块要挪一格给被拖的让位。
    /// 返回相对自身槽位的位移，被拖的那个（`from`）以及范围外的返回零。
    ///
    /// 用槽位中心的差值而不是固定的「一格宽」，是因为网格是多行的：
    /// 跨行时邻居要让一整行，横移时让一列。
    func shift(forIndex index: Int, from: Int, to: Int) -> CGSize {
        guard from != to, index != from else { return .zero }
        let targetIndex: Int
        if from < index, index <= to {
            targetIndex = index - 1
        } else if to <= index, index < from {
            targetIndex = index + 1
        } else {
            return .zero
        }
        let current = slotCenter(index)
        let target = slotCenter(targetIndex)
        return CGSize(width: target.x - current.x, height: target.y - current.y)
    }

    /// 换位判定：以图块中心相对**当前槽位中心**的位移来算，
    /// 必须越过半格再加 `margin` 才换位。
    ///
    /// 直接用「指针落在哪一格」会把灵敏度拉满：指针擦过边界就换位，
    /// 图标还没到目标位置，列表已经动了。这里改成对称阈值，
    /// 往回拖也要越过同样的距离才退回。
    func targetSlot(
        from current: Int,
        center: CGPoint,
        maxSlots: Int,
        margin: CGFloat = 12
    ) -> Int? {
        guard maxSlots > 0 else { return nil }
        let cols = max(1, columns)
        let clampedCurrent = min(max(0, current), maxSlots - 1)
        let origin = slotCenter(clampedCurrent)
        let currentCol = clampedCurrent % cols
        let currentRow = clampedCurrent / cols

        var col = currentCol
        var row = currentRow
        if abs(center.x - origin.x) > cellWidth / 2 + margin {
            col = min(max(0, currentCol + (center.x > origin.x ? 1 : -1)), cols - 1)
        }
        if abs(center.y - origin.y) > cellHeight / 2 + margin {
            row = max(0, currentRow + (center.y > origin.y ? 1 : -1))
        }

        let target = min(row * cols + col, maxSlots - 1)
        return target == clampedCurrent ? nil : target
    }

    /// 命中测试：页面坐标 → 页内槽位索引；越界收敛到 `[0, maxSlots)`。
    func slotIndex(at point: CGPoint, maxSlots: Int) -> Int? {
        guard columns > 0, maxSlots > 0 else { return nil }
        let rel = CGPoint(x: point.x - origin.x, y: point.y - origin.y)
        let col = min(max(0, Int((rel.x + spacing / 2) / cellWidth)), columns - 1)
        let row = max(0, Int((rel.y + spacing / 2) / cellHeight))
        return min(row * columns + col, maxSlots - 1)
    }
}

enum GridDirection {
    case left, right, up, down
}

struct GridSelection: Equatable {
    var pageIndex: Int
    var itemIndex: Int

    static let zero = GridSelection(pageIndex: 0, itemIndex: 0)
}

enum GridNavigation {
    static func move(
        _ direction: GridDirection,
        from selection: GridSelection,
        pageCounts: [Int],
        columns: Int
    ) -> GridSelection {
        guard !pageCounts.isEmpty, columns > 0 else { return .zero }
        var s = selection
        let pageCount = pageCounts[s.pageIndex]
        switch direction {
        case .left:
            if s.itemIndex > 0 {
                s.itemIndex -= 1
            } else if s.pageIndex > 0 {
                s.pageIndex -= 1
                s.itemIndex = max(0, pageCounts[s.pageIndex] - 1)
            }
        case .right:
            if s.itemIndex + 1 < pageCount {
                s.itemIndex += 1
            } else if s.pageIndex + 1 < pageCounts.count {
                s.pageIndex += 1
                s.itemIndex = 0
            }
        case .up:
            if s.itemIndex >= columns {
                s.itemIndex -= columns
            } else if s.pageIndex > 0 {
                let prevCount = pageCounts[s.pageIndex - 1]
                s.pageIndex -= 1
                s.itemIndex = min(max(0, prevCount - columns + s.itemIndex), prevCount - 1)
            }
        case .down:
            if s.itemIndex + columns < pageCount {
                s.itemIndex += columns
            } else if s.pageIndex + 1 < pageCounts.count {
                let nextCount = pageCounts[s.pageIndex + 1]
                s.pageIndex += 1
                s.itemIndex = min(s.itemIndex % columns, max(0, nextCount - 1))
            }
        }
        return s
    }

    static func clamp(_ selection: GridSelection, pageCounts: [Int]) -> GridSelection {
        guard !pageCounts.isEmpty else { return .zero }
        let page = min(max(0, selection.pageIndex), pageCounts.count - 1)
        let item = min(max(0, selection.itemIndex), max(0, pageCounts[page] - 1))
        return GridSelection(pageIndex: page, itemIndex: item)
    }

    static func page(_ index: Int, pageCounts: [Int]) -> GridSelection {
        guard !pageCounts.isEmpty else { return .zero }
        return GridSelection(pageIndex: min(max(0, index), pageCounts.count - 1), itemIndex: 0)
    }
}
