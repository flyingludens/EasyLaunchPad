import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var settings: EasyLaunchPadSettings
    @EnvironmentObject private var catalog: AppCatalog
    @State private var tab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            tabBar
            Rectangle()
                .fill(SwiftUITheme.ColorRole.hairline)
                .frame(height: SwiftUITheme.Layout.hairline)
            ScrollView {
                Group {
                    switch tab {
                    case .general:
                        GeneralSettingsView()
                    case .gestures:
                        GestureSettingsView()
                    case .apps:
                        AppManageSettingsView()
                    case .about:
                        AboutSettingsView()
                    }
                }
                .padding(.horizontal, Fd.Layout.windowPadding)
                .padding(.vertical, Fd.Layout.detailGutter)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(SwiftUITheme.ColorRole.surface)
        .preferredColorScheme(.dark)
        .frame(
            width: SwiftUITheme.Layout.settingsWindowWidth,
            height: SwiftUITheme.Layout.settingsWindowHeight
        )
    }

    private var tabBar: some View {
        HStack(spacing: SwiftUITheme.Layout.tabItemGap) {
            ForEach(SettingsTab.allCases) { item in
                let selected = tab == item
                Button {
                    tab = item
                } label: {
                    HStack(spacing: Md.Spacing.space4) {
                        Image(systemName: item.icon)
                            .font(SwiftUITheme.Font.iconLarge)
                        Text(item.title)
                            .font(SwiftUITheme.Font.bodyMedium)
                    }
                    .foregroundStyle(
                        selected
                            ? SwiftUITheme.ColorRole.onSecondaryContainer
                            : SwiftUITheme.ColorRole.onSurfaceVariant
                    )
                    .padding(.horizontal, SwiftUITheme.Layout.tabItemPaddingHorizontal)
                    .frame(minHeight: Fd.Layout.settingsRowHeight)
                    .background {
                        if selected {
                            RoundedRectangle(cornerRadius: Md.Shape.full, style: .continuous)
                                .fill(SwiftUITheme.ColorRole.secondaryContainer)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SwiftUITheme.Layout.tabBarPaddingHorizontal)
        .padding(.vertical, SwiftUITheme.Layout.tabBarPaddingVertical)
    }
}

private enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case gestures
    case apps
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "通用"
        case .gestures: return "手势"
        case .apps: return "应用管理"
        case .about: return "关于"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .gestures: return "hand.point.up.left"
        case .apps: return "square.grid.3x3"
        case .about: return "info.circle"
        }
    }
}
