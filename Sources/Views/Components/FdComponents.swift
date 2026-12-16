import SwiftUI

/// fang-material-style §4 自创组合件的 SwiftUI 端口。
/// 只读 MD/FD 令牌：分区、卡片、行、说明、按钮、开关、分段控件。

struct FdSegment<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var id: Value { value }
}

/// fd-section：分区标题 + 内容卡片
struct FdSection<Content: View>: View {
    let title: String
    private let content: Content

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SwiftUITheme.Layout.stackGap) {
            Text(title)
                .font(SwiftUITheme.Font.bodyMedium)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                .padding(.horizontal, Md.Spacing.space4)
            FdCard { content }
        }
    }
}

/// fd-card：分组卡片（surface-container-low + shape medium + 发丝描边）
struct FdCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            SwiftUITheme.ColorRole.surfaceContainerLow,
            in: RoundedRectangle(cornerRadius: SwiftUITheme.Layout.cardCorner, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SwiftUITheme.Layout.cardCorner, style: .continuous)
                .strokeBorder(SwiftUITheme.ColorRole.hairline, lineWidth: SwiftUITheme.Layout.hairline)
        )
    }
}

/// fd-row：设置行，标签左、定宽控件右
struct FdRow<Control: View>: View {
    let label: String
    private let control: Control

    init(label: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.control = control()
    }

    var body: some View {
        HStack(spacing: Md.Spacing.space12) {
            Text(label)
                .font(SwiftUITheme.Font.body)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
            Spacer(minLength: Md.Spacing.space8)
            control
        }
        .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
        .padding(.vertical, SwiftUITheme.Layout.rowVerticalPadding)
        .frame(minHeight: SwiftUITheme.Layout.rowMinHeight)
    }
}

/// fd-field：标签在上、内容占满剩余宽度（多行控件 / 段落）
struct FdFieldBlock<Content: View>: View {
    let label: String
    let note: String?
    private let content: Content

    init(_ label: String, note: String? = nil, @ViewBuilder content: () -> Content) {
        self.label = label
        self.note = note
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SwiftUITheme.Layout.stackGap) {
            Text(label)
                .font(SwiftUITheme.Font.body)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
            content
            if let note {
                Text(note)
                    .font(SwiftUITheme.Font.small)
                    .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
        .padding(.vertical, SwiftUITheme.Layout.blockVerticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// fd-note：说明 / 空状态块
struct FdNote: View {
    let text: String
    let color: Color
    let topPadding: CGFloat
    let bottomPadding: CGFloat

    init(
        _ text: String,
        color: Color = SwiftUITheme.ColorRole.onSurfaceVariant,
        topPadding: CGFloat = Md.Spacing.space8,
        bottomPadding: CGFloat = Md.Spacing.space8
    ) {
        self.text = text
        self.color = color
        self.topPadding = topPadding
        self.bottomPadding = bottomPadding
    }

    var body: some View {
        Text(text)
            .font(SwiftUITheme.Font.small)
            .foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
            .padding(.top, topPadding)
            .padding(.bottom, bottomPadding)
    }
}

/// 卡片内分隔线：MD divider 的 16 缩进 + 发丝厚度
struct FdDivider: View {
    var body: some View {
        Rectangle()
            .fill(SwiftUITheme.ColorRole.hairline)
            .frame(height: SwiftUITheme.Layout.hairline)
            .padding(.horizontal, Md.Divider.inset)
    }
}

enum FdButtonKind {
    case filled
    case outlined
    case text
}

/// 按钮：filled / outlined / text 三档，状态层按 MD hover / pressed
struct FdButton<Label: View>: View {
    let kind: FdButtonKind
    let action: () -> Void
    private let label: Label

    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovered = false

    init(
        kind: FdButtonKind = .outlined,
        action: @escaping () -> Void,
        @ViewBuilder label: () -> Label
    ) {
        self.kind = kind
        self.action = action
        self.label = label()
    }

    var body: some View {
        Button(action: action) { label }
            .buttonStyle(FdButtonStyle(kind: kind, isHovered: isHovered, isEnabled: isEnabled))
            .onHover { isHovered = $0 }
    }
}

struct FdButtonStyle: ButtonStyle {
    let kind: FdButtonKind
    let isHovered: Bool
    let isEnabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
        let stateOpacity: CGFloat = configuration.isPressed
            ? Md.State.pressed
            : (isHovered ? Md.State.hover : 0)
        configuration.label
            .font(SwiftUITheme.Font.button)
            .foregroundStyle(foregroundColor)
            .padding(.horizontal, horizontalPadding)
            .frame(minHeight: Fd.Layout.buttonHeight)
            .background {
                ZStack {
                    shape.fill(backgroundColor)
                    if isEnabled, stateOpacity > 0 {
                        shape.fill(stateColor.opacity(stateOpacity))
                    }
                }
            }
            .overlay {
                if kind == .outlined {
                    shape.strokeBorder(
                        isEnabled ? SwiftUITheme.ColorRole.outline : SwiftUITheme.ColorRole.outline.opacity(Md.Disabled.outlineOpacity),
                        lineWidth: SwiftUITheme.Layout.hairline
                    )
                }
            }
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.12), value: isHovered)
    }

    private var foregroundColor: Color {
        switch kind {
        case .filled:
            return isEnabled ? SwiftUITheme.ColorRole.onPrimary : SwiftUITheme.ColorRole.onSurface.opacity(Md.Disabled.labelOpacity)
        case .outlined, .text:
            return isEnabled ? SwiftUITheme.ColorRole.primary : SwiftUITheme.ColorRole.onSurface.opacity(Md.Disabled.labelOpacity)
        }
    }

    private var backgroundColor: Color {
        switch kind {
        case .filled:
            return isEnabled ? SwiftUITheme.ColorRole.primary : SwiftUITheme.ColorRole.onSurface.opacity(Md.Disabled.containerOpacity)
        case .outlined, .text:
            return .clear
        }
    }

    private var stateColor: Color {
        switch kind {
        case .filled:
            return SwiftUITheme.ColorRole.onPrimary
        case .outlined, .text:
            return SwiftUITheme.ColorRole.onSurface
        }
    }

    private var horizontalPadding: CGFloat {
        switch kind {
        case .filled:
            return Md.Component.buttonPaddingHorizontalFilled
        case .outlined:
            return Md.Component.buttonWithIconPaddingHorizontal
        case .text:
            return Md.Component.buttonPaddingHorizontalText
        }
    }
}

/// 开关：MD 轨道 / 滑块配色，按桌面密度缩放（见 SwiftUITheme.Layout 的注释）
struct FdSwitch: View {
    @Binding var isOn: Bool
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            ZStack(alignment: isOn ? .trailing : .leading) {
                Capsule()
                    .fill(isOn ? SwiftUITheme.ColorRole.primary : SwiftUITheme.ColorRole.surfaceContainerHighest)
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                isOn ? Color.clear : SwiftUITheme.ColorRole.outline,
                                lineWidth: SwiftUITheme.Layout.hairline
                            )
                    )
                    .frame(
                        width: SwiftUITheme.Layout.switchTrackWidth,
                        height: SwiftUITheme.Layout.switchTrackHeight
                    )
                Circle()
                    .fill(isOn ? SwiftUITheme.ColorRole.onPrimary : SwiftUITheme.ColorRole.outline)
                    .frame(
                        width: SwiftUITheme.Layout.switchKnobSize,
                        height: SwiftUITheme.Layout.switchKnobSize
                    )
                    .padding(.horizontal, SwiftUITheme.Layout.switchKnobInset)
            }
            .contentShape(Rectangle())
            .animation(.easeInOut(duration: 0.15), value: isOn)
            .opacity(isEnabled ? 1 : Md.Disabled.labelOpacity)
        }
        .buttonStyle(.plain)
    }
}

/// 设置行里的开关行
struct FdToggleRow: View {
    let label: String
    @Binding var isOn: Bool

    var body: some View {
        FdRow(label: label) {
            FdSwitch(isOn: $isOn)
        }
    }
}

/// fd-segmented：分段按钮（MD 无官方 SwiftUI 件，按标准令牌自写）
struct FdSegmentedControl<Value: Hashable>: View {
    let options: [FdSegment<Value>]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                let selected = selection == option.value
                Button {
                    selection = option.value
                } label: {
                    Text(option.title)
                        .font(SwiftUITheme.Font.bodyMedium)
                        .foregroundStyle(
                            selected
                                ? SwiftUITheme.ColorRole.onSecondaryContainer
                                : SwiftUITheme.ColorRole.onSurfaceVariant
                        )
                        .padding(.horizontal, Md.Spacing.space12)
                        .frame(height: SwiftUITheme.Layout.segmentedHeight)
                        .background {
                            if selected {
                                RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
                                    .fill(SwiftUITheme.ColorRole.secondaryContainer)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                if index < options.count - 1 {
                    Rectangle()
                        .fill(SwiftUITheme.ColorRole.hairline)
                        .frame(width: SwiftUITheme.Layout.hairline, height: Md.Spacing.space16)
                }
            }
        }
        .padding(Md.Spacing.space2)
        .background(
            SwiftUITheme.ColorRole.surfaceContainer,
            in: RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
                .strokeBorder(SwiftUITheme.ColorRole.hairline, lineWidth: SwiftUITheme.Layout.hairline)
        )
    }
}
