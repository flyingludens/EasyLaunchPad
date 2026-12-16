import AppKit
import SwiftUI

struct GeneralSettingsView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var settings: EasyLaunchPadSettings
    @EnvironmentObject private var catalog: AppCatalog
    @EnvironmentObject private var updateManager: UpdateManager
    @State private var statusText = ""

    private var orderBasisBinding: Binding<AppOrderBasis> {
        Binding(
            get: { catalog.orderBasis },
            set: { catalog.setOrderBasis($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Fd.Layout.sectionGap) {
            FdSection(title: "快捷键") {
                FdRow(label: "呼出 / 关闭 EasyLaunchPad") {
                    HotkeyRecorderView { paused in
                        state.setHotkeyPaused(paused)
                    }
                    .environmentObject(settings)
                }
                if settings.hotkeyConflict {
                    FdNote("快捷键已被其他应用占用，请更换", color: SwiftUITheme.ColorRole.error)
                } else {
                    FdNote("点击后按下新快捷键（需包含 ⌘⌥⌃⇧ 或功能键），按 Esc 取消")
                }
            }
            FdSection(title: "显示") {
                FdRow(label: "图标大小") {
                    FdSegmentedControl(
                        options: IconSizeLevel.allCases.map { FdSegment(value: $0, title: $0.title) },
                        selection: $settings.iconSize
                    )
                }
                FdDivider()
                FdRow(label: "排列顺序依据") {
                    FdSegmentedControl(
                        options: AppOrderBasis.allCases.map { FdSegment(value: $0, title: $0.title) },
                        selection: orderBasisBinding
                    )
                }
                FdNote("默认按应用加入的顺序排列；拖动图标调整位置后会自动切到「自定义」。")
                FdDivider()
                FdFieldBlock("背景不透明度", note: "100% 完全不透明；向左拖动让桌面逐渐透出。") {
                    VStack(alignment: .leading, spacing: SwiftUITheme.Layout.stackGap) {
                        HStack(spacing: Md.Spacing.space12) {
                            Slider(value: $settings.backgroundOpacity, in: 0...1)
                                .tint(SwiftUITheme.ColorRole.primary)
                            Text("\(Int((settings.backgroundOpacity * 100).rounded()))%")
                                .font(SwiftUITheme.Font.small)
                                .monospacedDigit()
                                .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                                .frame(minWidth: SwiftUITheme.Layout.percentLabelMinWidth, alignment: .trailing)
                        }
                        backgroundPreview
                    }
                }
                FdDivider()
                FdToggleRow(label: "图标入场动画", isOn: $settings.iconEntryAnimation)
                FdDivider()
                FdToggleRow(label: "显示系统应用", isOn: $settings.showSystemApps)
                FdNote("关闭后不扫描 /System/Applications；系统应用（如计算器）可按住 Option 按需隐藏。")
            }
            FdSection(title: "软件更新") {
                FdToggleRow(label: "自动检查更新", isOn: $settings.autoCheckUpdates)
                FdDivider()
                FdRow(label: "当前版本 \(updateManager.currentVersion)") {
                    FdButton(kind: .outlined) {
                        updateManager.checkForUpdates()
                    } label: {
                        Text(updateManager.state == .checking ? "检查中…" : "检查更新")
                    }
                    .disabled(updateManager.state == .checking)
                }
                updateStatusView
            }
            FdSection(title: "启动") {
                FdToggleRow(label: "登录时自动启动", isOn: $settings.autoStart)
                FdNote(statusText)
                if let error = settings.autoStartError {
                    FdDivider()
                    HStack(spacing: Md.Spacing.space12) {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(SwiftUITheme.Font.small)
                            .foregroundStyle(SwiftUITheme.ColorRole.error)
                        Spacer(minLength: Md.Spacing.space8)
                        FdButton(kind: .text) {
                            NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                        } label: {
                            Text("在访达中显示")
                        }
                    }
                    .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
                    .padding(.vertical, SwiftUITheme.Layout.rowVerticalPadding)
                }
            }
        }
        .onAppear {
            statusText = settings.autoStartStatusText()
        }
        .onChange(of: settings.autoStart) { _, _ in
            statusText = settings.autoStartStatusText()
        }
    }

    /// 背景样式预览：模拟桌面（模糊随透明度变化）+ 压暗遮罩 + 图标示意。
    @ViewBuilder
    private var backgroundPreview: some View {
        let appearance = BackgroundAppearance(opacity: settings.backgroundOpacity)
        let shape = RoundedRectangle(cornerRadius: Md.Shape.medium, style: .continuous)
        ZStack {
            // 模拟桌面：MD 中性色阶随透明度显出，压暗遮罩随透明度加深
            LinearGradient(
                colors: [
                    SwiftUITheme.ColorRole.primary,
                    SwiftUITheme.ColorRole.outline,
                    SwiftUITheme.ColorRole.secondaryContainer,
                    SwiftUITheme.ColorRole.surfaceContainerHighest,
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .blur(radius: appearance.previewBlurRadius)
            .overlay(
                SwiftUITheme.ColorRole.scrim.opacity(appearance.dimOpacity)
            )
            HStack(spacing: Md.Spacing.space8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(
                        width: SwiftUITheme.Layout.previewIconSize,
                        height: SwiftUITheme.Layout.previewIconSize
                    )
                Text("EasyLaunchPad")
                    .font(SwiftUITheme.Font.body)
                    .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
            }
        }
        .frame(height: SwiftUITheme.Layout.previewHeight)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(SwiftUITheme.ColorRole.hairline, lineWidth: SwiftUITheme.Layout.hairline)
        )
        .animation(.easeInOut(duration: 0.2), value: settings.backgroundOpacity)
    }

    @ViewBuilder
    private var updateStatusView: some View {
        switch updateManager.state {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: Md.Spacing.space8) {
                ProgressView()
                    .controlSize(.small)
                    .tint(SwiftUITheme.ColorRole.primary)
                Text("正在检查更新…")
                    .font(SwiftUITheme.Font.small)
                    .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
            }
            .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
            .padding(.bottom, Md.Spacing.space8)
        case .upToDate:
            FdNote("已是最新版本", color: SwiftUITheme.ColorRole.positive)
        case .updateAvailable(let release):
            VStack(alignment: .leading, spacing: SwiftUITheme.Layout.stackGap) {
                Label("发现新版本 v\(release.version)", systemImage: "arrow.down.circle")
                    .font(SwiftUITheme.Font.small)
                    .foregroundStyle(SwiftUITheme.ColorRole.primary)
                FdButton(kind: .filled) {
                    updateManager.downloadAndInstall(release)
                } label: {
                    Text("下载并安装 v\(release.version)")
                }
            }
            .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
            .padding(.bottom, Md.Spacing.space8)
        case .downloading(let release):
            VStack(alignment: .leading, spacing: Md.Spacing.space4) {
                HStack(spacing: Md.Spacing.space8) {
                    Text("正在下载 v\(release.version)")
                        .font(SwiftUITheme.Font.small)
                        .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                    Spacer(minLength: Md.Spacing.space8)
                    Text("\(Int((updateManager.downloadProgress * 100).rounded()))%")
                        .font(SwiftUITheme.Font.small)
                        .monospacedDigit()
                        .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
                }
                ProgressView(value: updateManager.downloadProgress)
                    .tint(SwiftUITheme.ColorRole.primary)
            }
            .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
            .padding(.bottom, Md.Spacing.space8)
        case .installing:
            HStack(spacing: Md.Spacing.space8) {
                ProgressView()
                    .controlSize(.small)
                    .tint(SwiftUITheme.ColorRole.primary)
                Text("正在安装，完成后将自动重启…")
                    .font(SwiftUITheme.Font.small)
                    .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
            }
            .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
            .padding(.bottom, Md.Spacing.space8)
        case .failed(let message):
            FdNote(message, color: SwiftUITheme.ColorRole.error)
        }
    }
}
