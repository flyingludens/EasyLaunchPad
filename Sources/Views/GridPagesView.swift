import SwiftUI

/// 首个图块在页面坐标空间中的原点（拖拽命中测试用）。
/// 各页布局一致，该值全页相同。
struct GridOriginKey: PreferenceKey {
    static var defaultValue: CGPoint = .zero
    static func reduce(value: inout CGPoint, nextValue: () -> CGPoint) {
        value = nextValue()
    }
}

struct GridPagesView: View {
    let pages: [[AppItem]]
    let selection: GridSelection
    let columns: Int
    /// 每页容量，用于把全局索引换算成页内索引。
    let perPage: Int
    let highlight: String
    let deleteMode: Bool
    let jigglePhase: Double
    let size: IconSizeLevel
    let entered: Bool
    let animationEnabled: Bool
    // 拖拽排序
    let dragEnabled: Bool
    let dragAppID: String?
    /// 换位预览的起点/落点（页内索引）。被拖图块自身不参与让位位移。
    let dragFrom: Int?
    let dragTo: Int?
    let gridOriginPage: CGPoint
    let onGridOrigin: (CGPoint) -> Void
    let onDragStart: (AppItem, CGPoint) -> Void
    let onDragMove: (AppItem, CGPoint, CGPoint) -> Void
    let onDragEnd: (AppItem, CGPoint) -> Void
    let onSelect: (AppItem) -> Void
    let onBadge: (AppItem) -> Void
    /// 右键菜单动作工厂；为 nil 时不提供右键菜单。
    let contextActions: ((AppItem) -> IconContextActions)?

    var body: some View {
        GeometryReader { geo in
            HStack(spacing: 0) {
                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                    GridPageView(
                        page: page,
                        columns: columns,
                        highlight: highlight,
                        pageIndex: index,
                        deleteMode: deleteMode,
                        jigglePhase: jigglePhase,
                        size: size,
                        entered: entered,
                        animationEnabled: animationEnabled,
                        spaceName: "gridPage-\(index)",
                        dragEnabled: dragEnabled,
                        dragAppID: dragAppID,
                        dragFrom: dragFrom.map { $0 - index * perPage },
                        dragTo: dragTo.map { $0 - index * perPage },
                        gridOriginPage: gridOriginPage,
                        onDragStart: onDragStart,
                        onDragMove: onDragMove,
                        onDragEnd: onDragEnd,
                        selectedIndex: selection.pageIndex == index ? selection.itemIndex : nil,
                        onSelect: onSelect,
                        onBadge: onBadge,
                        contextActions: contextActions
                    )
                    // 所有页面同宽同高、内容顶部对齐，保证页间布局一致。
                    // 页面必须裁剪：行数按 tileHeight 估算，实际内容可能比容器高，
                    // 不裁剪时溢出的图块会画到下方页码区并抢走那里的点击。
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
                    // 被拖图块所在的页面整体提层，跨页拖拽时不会被相邻页盖住
                    .zIndex(dragAppID.map { id in
                        page.contains(where: { $0.id == id }) ? 1 : 0
                    } ?? 0)
                }
            }
            .offset(x: -CGFloat(selection.pageIndex) * geo.size.width)
            .animation(.easeInOut(duration: 0.18), value: selection.pageIndex)
        }
        .onPreferenceChange(GridOriginKey.self) { onGridOrigin($0) }
    }
}

struct GridPageView: View {
    let page: [AppItem]
    let columns: Int
    let highlight: String
    let pageIndex: Int
    let deleteMode: Bool
    let jigglePhase: Double
    let size: IconSizeLevel
    let entered: Bool
    let animationEnabled: Bool
    let spaceName: String
    let dragEnabled: Bool
    let dragAppID: String?
    /// 换位预览的起点/落点（页内索引）。被拖图块自身不参与让位位移。
    let dragFrom: Int?
    let dragTo: Int?
    let gridOriginPage: CGPoint
    let onDragStart: (AppItem, CGPoint) -> Void
    let onDragMove: (AppItem, CGPoint, CGPoint) -> Void
    let onDragEnd: (AppItem, CGPoint) -> Void
    let selectedIndex: Int?
    let onSelect: (AppItem) -> Void
    let onBadge: (AppItem) -> Void
    let contextActions: ((AppItem) -> IconContextActions)?

    private var geometry: GridGeometry {
        GridGeometry(
            columns: columns,
            tileWidth: size.tileWidth,
            tileHeight: size.tileHeight,
            spacing: size.spacing,
            origin: gridOriginPage
        )
    }

    /// 让位位移：`dragFrom` 与 `dragTo` 之间的图块挪一格。
    private func shift(for index: Int) -> CGSize {
        guard let from = dragFrom, let to = dragTo,
              page.indices.contains(from), page.indices.contains(to)
        else { return .zero }
        return geometry.shift(forIndex: index, from: from, to: to)
    }

    /// 落点槽位中心：只给被拖的那个图块，供松手时换算位移。
    private func landingCenter(for index: Int) -> CGPoint? {
        guard let from = dragFrom, let to = dragTo, index == from,
              page.indices.contains(to)
        else { return nil }
        return geometry.slotCenter(to)
    }

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.fixed(size.tileWidth), spacing: size.spacing), count: columns),
            spacing: size.spacing
        ) {
            ForEach(Array(page.enumerated()), id: \.element.id) { index, app in
                IconTileView(
                    app: app,
                    isSelected: selectedIndex == index,
                    highlight: highlight,
                    jiggle: deleteMode
                        ? sin(jigglePhase + Double(index) * 0.7) * 1.2
                        : 0,
                    deleteMode: deleteMode,
                    size: size,
                    entered: entered,
                    revealDelay: Double(index / columns) * 0.025,
                    animationEnabled: animationEnabled,
                    action: { onSelect(app) },
                    onBadge: { onBadge(app) },
                    contextActions: contextActions?(app),
                    dragSpaceName: dragEnabled ? spaceName : nil,
                    isDragged: dragAppID == app.id,
                    reportsGridOrigin: index == 0,
                    slotCenterPage: geometry.slotCenter(index),
                    extraOffset: shift(for: index),
                    landingCenter: landingCenter(for: index),
                    onDragStarted: dragEnabled ? { onDragStart(app, $0) } : nil,
                    onDragMoved: dragEnabled ? { pointer, center in onDragMove(app, pointer, center) } : nil,
                    onDragEnded: dragEnabled ? { onDragEnd(app, $0) } : nil
                )
            }
        }
        .coordinateSpace(name: spaceName)
    }
}
