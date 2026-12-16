import AppKit
import SwiftUI

/// 隐藏应用列表（设置页「应用管理」使用），按 MD 列表行令牌排版。
struct HiddenAppsList: View {
    @EnvironmentObject private var catalog: AppCatalog

    var body: some View {
        if catalog.hiddenRecords.isEmpty {
            FdNote(
                "没有隐藏的应用",
                topPadding: Md.Spacing.space12,
                bottomPadding: Md.Spacing.space12
            )
        } else {
            VStack(spacing: 0) {
                ForEach(Array(catalog.hiddenRecords.enumerated()), id: \.element.id) { index, record in
                    if index > 0 {
                        FdDivider()
                    }
                    HStack(spacing: Md.Spacing.space12) {
                        Image(
                            nsImage: record.url.map { NSWorkspace.shared.icon(forFile: $0.path) }
                                ?? NSWorkspace.shared.icon(for: .application)
                        )
                        .resizable()
                        .frame(
                            width: SwiftUITheme.Layout.listAppIconSize,
                            height: SwiftUITheme.Layout.listAppIconSize
                        )
                        Text(record.name)
                            .font(SwiftUITheme.Font.body)
                            .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
                            .lineLimit(1)
                        Spacer(minLength: Md.Spacing.space8)
                        FdButton(kind: .text) {
                            catalog.unhide(record.id)
                        } label: {
                            Text("恢复")
                        }
                    }
                    .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
                    .frame(minHeight: SwiftUITheme.Layout.listRowHeight)
                }
            }
        }
    }
}
