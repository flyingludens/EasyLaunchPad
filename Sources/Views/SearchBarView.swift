import SwiftUI

struct SearchBarView: View {
    @Binding var text: String
    var focused: FocusState<Bool>.Binding

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
    }

    var body: some View {
        HStack(spacing: SwiftUITheme.Layout.fieldGap) {
            Image(systemName: "magnifyingglass")
                .font(SwiftUITheme.Font.icon)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
            TextField(
                "",
                text: $text,
                prompt: Text("搜索应用").foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
            )
            .textFieldStyle(.plain)
            .font(SwiftUITheme.Font.body)
            .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
            .focused(focused)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(SwiftUITheme.Font.icon)
                        .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, SwiftUITheme.Layout.searchFieldPaddingHorizontal)
        .frame(width: SwiftUITheme.Layout.searchFieldWidth, height: LaunchpadLayoutMetrics.searchBarHeight)
        .background(SwiftUITheme.ColorRole.surfaceContainerHigh, in: shape)
        .overlay(
            shape.strokeBorder(
                focused.wrappedValue
                    ? SwiftUITheme.ColorRole.primary
                    : SwiftUITheme.ColorRole.fieldOutline,
                lineWidth: focused.wrappedValue
                    ? Fd.Layout.focusRingWidth
                    : SwiftUITheme.Layout.hairline
            )
        )
        .contentShape(shape)
        .onTapGesture {
            focused.wrappedValue = true
        }
    }
}
