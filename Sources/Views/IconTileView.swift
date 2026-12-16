import AppKit
import SwiftUI

/// 图块按压状态的环境传递：按压效果只作用于图标本体（经典 Launchpad 样式）。
private struct TilePressedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var tilePressed: Bool {
        get { self[TilePressedKey.self] }
        set { self[TilePressedKey.self] = newValue }
    }
}

/// 图标按钮按下反馈：图标本体缩小变暗，抬起即恢复。
struct IconPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .environment(\.tilePressed, configuration.isPressed)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct IconTileView: View {
    let app: AppItem
    let isSelected: Bool
    let highlight: String
    let jiggle: Double
    let deleteMode: Bool
    let size: IconSizeLevel
    let entered: Bool
    let revealDelay: Double
    let animationEnabled: Bool
    let action: () -> Void
    let onBadge: () -> Void
    /// 右键菜单动作。为 nil 时不提供右键菜单（如搜索态）。
    var contextActions: IconContextActions? = nil

    // 拖拽排序（未启用时回调为 nil，不参与布局）
    var dragSpaceName: String? = nil
    var isDragged: Bool = false
    var reportsGridOrigin: Bool = false
    /// 图块中心在页面坐标空间中的位置（拖动期间布局不动，始终是抓取时的槽位）。
    var slotCenterPage: CGPoint = .zero
    /// 让位位移：换位预览时其他图块向被拖图块让出的一格。
    var extraOffset: CGSize = .zero
    /// 落点槽位中心：松手时把「指针下」的视觉位置换算成相对落点的位移，
    /// 避免重排后布局一跳、图标先闪一下。
    var landingCenter: CGPoint? = nil
    var onDragStarted: ((CGPoint) -> Void)? = nil
    /// 指针位置与图块中心（都相对页面坐标）。换位判定用中心：
    /// 以指针判定会在图标还没到目标位置时就换位。
    var onDragMoved: ((_ pointer: CGPoint, _ center: CGPoint) -> Void)? = nil
    var onDragEnded: ((CGPoint) -> Void)? = nil

    @State private var icon: NSImage?
    @State private var dragging = false
    /// 拖动位移（相对抓取瞬间）。只在本图块内部：指针每动一次只重算这一个视图，
    /// 换成父视图的统一状态会让整棵网格跟着重算，拖起来就卡。
    @State private var pointerDelta: CGSize = .zero
    @State private var dragStartLocation: CGPoint = .zero

    /// 名称富文本（搜索命中片段加粗高亮）。
    /// 不缓存：AttributedString 构造开销极小，而把缓存写回 @State 属于
    /// 「视图更新过程中修改状态」，SwiftUI 会告警并额外触发一次视图失效。
    private var attributedName: AttributedString {
        var result = AttributedString(app.name)
        result.font = SwiftUITheme.Font.bodyMedium
        result.foregroundColor = SwiftUITheme.ColorRole.onSurface
        if !highlight.isEmpty, let range = result.range(of: highlight, options: [.caseInsensitive]) {
            result[range].font = SwiftUITheme.Font.bodyStrong
            result[range].backgroundColor = SwiftUITheme.ColorRole.onSurface.opacity(Md.State.focus)
        }
        return result
    }

    /// 命中区域：图标方框 + 名称文本的并集，外扩 `hitTolerance`。
    /// 图块本身（含名称两侧留白与图标上下的空白）不参与命中，
    /// 避免点在图块留白处就误启动应用。
    private var hitShape: IconHitShape {
        IconHitShape(size: size, nameHeight: size.nameHeight)
    }

    var body: some View {
        ZStack {
            Button(action: deleteMode ? {} : action) {
                VStack(spacing: size.nameSpacing) {
                    ZStack {
                        RoundedRectangle(cornerRadius: size.iconCornerRadius, style: .continuous)
                            .fill(SwiftUITheme.ColorRole.onSurface.opacity(isSelected ? Md.State.focus : 0))
                            .frame(width: size.ringPoint, height: size.ringPoint)
                            .scaleEffect(isSelected ? 1 : 0.9)
                            .animation(.spring(duration: 0.25), value: isSelected)
                        iconView
                    }
                    Text(attributedName)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .shadow(color: SwiftUITheme.ColorRole.textShadow, radius: 1, y: 1)
                        .frame(width: size.nameWidth, height: size.nameHeight)
                }
                .frame(width: size.tileWidth, height: size.tileHeight)
                // 关键：命中形状收紧到图标+名称本体。
                // 之前用 Rectangle() 覆盖整个图块，图块留白（尤其图标左右两侧
                // 各 (tileWidth-iconPoint)/2 的空白）也会响应点击。
                .contentShape(hitShape)
                .compositingGroup()
            }
            .buttonStyle(IconPressStyle())
            .overlay(alignment: .topTrailing) {
                if deleteMode {
                    Button(action: onBadge) {
                        Image(systemName: "x.circle.fill")
                            .font(SwiftUITheme.Font.icon)
                            .foregroundStyle(SwiftUITheme.ColorRole.onError, SwiftUITheme.ColorRole.error)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, size.badgeTrailing)
                    .padding(.top, size.badgeTop)
                    // 拖拽中角标不吃事件，避免拖拽结束误触发删除对话框
                    .allowsHitTesting(!dragging)
                }
            }
        }
        .background { gridOriginReader }
        .rotationEffect(.degrees(jiggle))
        .offset(x: jiggle * 0.55)
        // 抓起来时轻微放大 + 投影：拖动过程要有「拿在手里」的反馈
        .scaleEffect(dragging ? 1.05 : 1)
        .shadow(
            color: SwiftUITheme.ColorRole.scrim.opacity(
                dragging ? Md.Elevation.Level3.ambient.alpha : 0
            ),
            radius: Md.Elevation.Level3.ambient.blur,
            y: Md.Elevation.Level3.ambient.y
        )
        .shadow(
            color: SwiftUITheme.ColorRole.scrim.opacity(
                dragging ? Md.Elevation.Level3.key.alpha : 0
            ),
            radius: Md.Elevation.Level3.key.blur,
            y: Md.Elevation.Level3.key.y
        )
        .animation(.easeOut(duration: 0.12), value: dragging)
        // 让位位移带弹性动画：别的图块被「挤开」一格
        .offset(extraOffset)
        .animation(.spring(response: 0.28, dampingFraction: 0.86), value: extraOffset)
        // 拖动位移放在动画作用域之外：它必须逐帧跟手，一旦被动画化就滞后
        .offset(pointerDelta)
        .opacity(entered ? 1 : 0)
        .offset(y: entered ? 0 : 40)
        .scaleEffect(entered ? 1 : 0.85)
        .zIndex(isDragged ? 1 : 0)
        .animation(
            animationEnabled
                ? .spring(response: 0.28, dampingFraction: 0.8).delay(revealDelay)
                : nil,
            value: entered
        )
        .transition(.scale(scale: 0.6).combined(with: .opacity))
        .simultaneousGesture(dragGesture)
        // 右键菜单与左键共用同一命中形状：留白处既不启动也不弹菜单，
        // 避免「点留白误开应用」修好后右键又在留白处响应，行为不一致。
        .contentShape(hitShape)
        .contextMenu {
            if let contextActions {
                IconContextMenuContent(app: app, actions: contextActions)
            }
        }
        .task(id: app.id) {
            await loadIcon()
        }
    }

    /// 新装应用在拷贝 / 签名完成前，系统只返回带禁用标记的通用占位图。
    /// 占位图不进缓存，这里按退避重试；bundle 就绪后自动换成真实图标。
    private func loadIcon() async {
        let maxAttempts = 30
        var attempt = 0
        while !Task.isCancelled {
            let result = await IconStore.shared.loadIcon(for: app.url)
            icon = result.image
            guard result.isPlaceholder, attempt < maxAttempts else { return }
            let delay = min(0.4 * pow(1.5, Double(attempt)), 4.0)
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            attempt += 1
        }
    }

    /// 首个图块上报自身在页面坐标空间中的原点，供命中测试定位网格。
    /// 各页布局一致，页面空间原点全页相同。
    @ViewBuilder
    private var gridOriginReader: some View {
        if reportsGridOrigin, let name = dragSpaceName {
            GeometryReader { geo in
                Color.clear.preference(
                    key: GridOriginKey.self,
                    value: geo.frame(in: .named(name)).origin
                )
            }
        }
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named(dragSpaceName ?? "gridPage"))
            .onChanged { value in
                guard onDragStarted != nil else { return }
                if !dragging {
                    dragging = true
                    dragStartLocation = value.location
                    onDragStarted?(value.location)
                }
                pointerDelta = CGSize(
                    width: value.location.x - dragStartLocation.x,
                    height: value.location.y - dragStartLocation.y
                )
                // 换位判定用图块中心：指针抓在边缘时，图标还没到目标位置就不该换
                let center = CGPoint(
                    x: slotCenterPage.x + pointerDelta.width,
                    y: slotCenterPage.y + pointerDelta.height
                )
                onDragMoved?(value.location, center)
            }
            .onEnded { value in
                guard dragging else { return }
                dragging = false

                let visual = CGPoint(
                    x: slotCenterPage.x + pointerDelta.width,
                    y: slotCenterPage.y + pointerDelta.height
                )

                // 换算落点位移、以及父视图的换数组，必须落在同一个「禁动画」事务里。
                // 只写其中一半会让动画从旧的渲染值起步：布局已经移到落点，
                // 位移却还是相对旧槽位算的，画面先横向跳一格再滑回来。
                // 跨页时拿不到落点中心，直接归零（宁可瞬移也不跳）。
                var transaction = Transaction()
                transaction.disablesAnimations = true
                withTransaction(transaction) {
                    if let landingCenter {
                        pointerDelta = GridGeometry.landingOffset(
                            visualCenter: visual,
                            targetCenter: landingCenter
                        )
                    } else {
                        pointerDelta = .zero
                    }
                    onDragEnded?(value.location)
                }

                // 从落点位移收回 0：图标从指针位置滑进格子
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    pointerDelta = .zero
                }
            }
    }

    @Environment(\.tilePressed) private var tilePressed

    @ViewBuilder
    private var iconView: some View {
        if let icon {
            Image(nsImage: icon)
                .resizable()
                .frame(width: size.iconPoint, height: size.iconPoint)
                .scaleEffect(tilePressed ? 0.88 : 1)
                .opacity(tilePressed ? 0.55 : 1)
                .animation(.easeOut(duration: 0.12), value: tilePressed)
                .shadow(
                    color: SwiftUITheme.ColorRole.scrim.opacity(Md.Elevation.Level1.ambient.alpha),
                    radius: Md.Elevation.Level1.ambient.blur,
                    y: Md.Elevation.Level1.ambient.y
                )
        } else {
            RoundedRectangle(cornerRadius: size.iconCornerRadius, style: .continuous)
                .fill(SwiftUITheme.ColorRole.onSurface.opacity(Md.State.focus))
                .frame(width: size.iconPoint, height: size.iconPoint)
        }
    }
}

// MARK: - 命中形状

/// 图块的命中形状：图标方框 + 名称文本，两者取并集并外扩 `hitTolerance`。
/// 几何计算在 `IconHitGeometry` 里，本类型只负责转成 SwiftUI 的 Path。
struct IconHitShape: Shape {
    let size: IconSizeLevel
    let nameHeight: CGFloat

    func path(in rect: CGRect) -> Path {
        let geometry = IconHitGeometry(size: size)
        let expanded = { (r: CGRect) in r.insetBy(dx: -geometry.tolerance, dy: -geometry.tolerance) }
        var path = Path()
        path.addRoundedRect(
            in: expanded(geometry.iconRect(in: rect)),
            cornerSize: CGSize(width: size.iconCornerRadius, height: size.iconCornerRadius),
            style: .continuous
        )
        // 图标与名称之间的连接带：不留这段会让图标正下方出现点击死区
        path.addRect(expanded(geometry.bridgeRect(in: rect)))
        path.addRoundedRect(
            in: expanded(geometry.nameRect(in: rect)),
            cornerSize: CGSize(width: Md.Shape.extraSmall, height: Md.Shape.extraSmall),
            style: .continuous
        )
        return path
    }
}

// MARK: - 右键菜单

/// 图块右键菜单可执行的动作集合。
/// 由 `EasyLaunchPadView` 组装，图块只负责展示菜单。
struct IconContextActions {
    let open: () -> Void
    let showInFinder: () -> Void
    let pinToDock: () -> Void
    let isPinned: Bool
    let hide: () -> Void
    let moveToTrash: () -> Void
}

/// 右键菜单内容：打开 / 在访达中显示 / 固定到程序坞 / 隐藏 / 移到废纸篓。
private struct IconContextMenuContent: View {
    let app: AppItem
    let actions: IconContextActions

    var body: some View {
        Button("打开 \(app.name)") { actions.open() }

        Divider()

        Button("在访达中显示") { actions.showInFinder() }

        if actions.isPinned {
            Button("从程序坞移除") { actions.pinToDock() }
        } else {
            Button("固定到程序坞") { actions.pinToDock() }
        }

        Divider()

        Button("从 EasyLaunchPad 隐藏") { actions.hide() }

        Button("移到废纸篓", role: .destructive) { actions.moveToTrash() }
    }
}
