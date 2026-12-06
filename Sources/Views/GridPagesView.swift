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
    let highlight: String
    let deleteMode: Bool
    let jigglePhase: Double
    let size: IconSizeLevel
    let entered: Bool
    let animationEnabled: Bool
    // 拖拽排序
    let dragEnabled: Bool
    let dragAppID: String?
    /// 拖动中的图块视觉副本（由父视图按指针摆放），不参与网格布局。
    let overlayApp: AppItem?
    let overlayCenter: CGPoint
    let gridOriginPage: CGPoint
    let onGridOrigin: (CGPoint) -> Void
    let onDragStart: (AppItem, CGPoint) -> Void
    let onDragMove: (AppItem, CGPoint) -> Void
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
                        overlayApp: overlayApp.map { app in
                            page.contains(where: { $0.id == app.id }) ? app : nil
                        } ?? nil,
                        overlayCenter: overlayCenter,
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
    /// 拖动中的图块视觉副本（由父视图按指针摆放），不参与网格布局。
    let overlayApp: AppItem?
    let overlayCenter: CGPoint
    let gridOriginPage: CGPoint
    let onDragStart: (AppItem, CGPoint) -> Void
    let onDragMove: (AppItem, CGPoint) -> Void
    let onDragEnd: (AppItem, CGPoint) -> Void
    let selectedIndex: Int?
    let onSelect: (AppItem) -> Void
    let onBadge: (AppItem) -> Void
    let contextActions: ((AppItem) -> IconContextActions)?

    var body: some View {
        ZStack(alignment: .topLeading) {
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
                    onDragStarted: dragEnabled ? { onDragStart(app, $0) } : nil,
                    onDragMoved: dragEnabled ? { onDragMove(app, $0) } : nil,
                    onDragEnded: dragEnabled ? { onDragEnd(app, $0) } : nil
                )
            }
        }
        // 拖动副本：脱离网格，只按指针摆放，因此换位动画与它无关。
        // 位置变化必须显式关掉动画——换位的 withAnimation 会连带动画这里。
        if let overlayApp {
            let offset = DragOverlayGeometry.topLeftOffset(
                forCenter: overlayCenter,
                tileSize: CGSize(width: size.tileWidth, height: size.tileHeight)
            )
            IconTileView(
                app: overlayApp,
                isSelected: false,
                highlight: "",
                jiggle: 0,
                deleteMode: false,
                size: size,
                entered: true,
                revealDelay: 0,
                animationEnabled: false,
                action: {},
                onBadge: {},
                contextActions: nil,
                isDragged: false,
                reportsGridOrigin: false
            )
            .frame(width: size.tileWidth, height: size.tileHeight)
            .offset(x: offset.width, y: offset.height)
            .transaction { $0.animation = nil }
            .allowsHitTesting(false)
            .zIndex(1)
        }
        }
        .coordinateSpace(name: spaceName)
    }
}
