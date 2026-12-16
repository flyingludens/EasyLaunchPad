import SwiftUI

struct PageDotsView: View {
    let pageCount: Int
    let currentPage: Int
    var onSelect: ((Int) -> Void)? = nil

    var body: some View {
        HStack(spacing: SwiftUITheme.Layout.pageDotsSpacing) {
            ForEach(0..<pageCount, id: \.self) { index in
                let active = index == currentPage
                Circle()
                    .fill(
                        active
                            ? SwiftUITheme.ColorRole.onSurface
                            : SwiftUITheme.ColorRole.onSurface.opacity(Md.Disabled.labelOpacity)
                    )
                    .frame(
                        width: active
                            ? SwiftUITheme.Layout.pageDotActiveSize
                            : SwiftUITheme.Layout.pageDotInactiveSize,
                        height: active
                            ? SwiftUITheme.Layout.pageDotActiveSize
                            : SwiftUITheme.Layout.pageDotInactiveSize
                    )
                    .animation(.easeInOut(duration: 0.2), value: currentPage)
                    .frame(
                        width: SwiftUITheme.Layout.pageDotHitSize,
                        height: SwiftUITheme.Layout.pageDotHitSize
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { onSelect?(index) }
            }
        }
        .padding(.vertical, SwiftUITheme.Layout.pageDotsVerticalPadding)
    }
}
