import AppKit
import SwiftUI

/// 本项目的 fang-material-style 主题适配层：把 MD/FD 基准令牌映射成语义色、
/// 字号与桌面布局值。业务视图只读这里，不写裸色值 / 字号 / 圆角。
enum SwiftUITheme {

    // MARK: - 颜色角色（全部来自 Md.Color 或 color-extras 端口）

    enum ColorRole {
        static let surface = Color(nsColor: Md.Color.surface)
        static let surfaceContainerLow = Color(nsColor: Md.Color.surfaceContainerLow)
        static let surfaceContainer = Color(nsColor: Md.Color.surfaceContainer)
        static let surfaceContainerHigh = Color(nsColor: Md.Color.surfaceContainerHigh)
        static let surfaceContainerHighest = Color(nsColor: Md.Color.surfaceContainerHighest)
        static let onSurface = Color(nsColor: Md.Color.onSurface)
        static let onSurfaceVariant = Color(nsColor: Md.Color.onSurfaceVariant)
        static let outline = Color(nsColor: Md.Color.outline)
        static let outlineVariant = Color(nsColor: Md.Color.outlineVariant)
        static let primary = Color(nsColor: Md.Color.primary)
        static let onPrimary = Color(nsColor: Md.Color.onPrimary)
        static let secondaryContainer = Color(nsColor: Md.Color.secondaryContainer)
        static let onSecondaryContainer = Color(nsColor: Md.Color.onSecondaryContainer)
        static let error = Color(nsColor: Md.Color.error)
        static let onError = Color(nsColor: Md.Color.onError)
        static let positive = Color(nsColor: AppKitTheme.Semantic.positive)
        static let dangerDim = Color(nsColor: AppKitTheme.Semantic.dangerDim)
        static let scrim = Color(nsColor: Md.Color.scrim)

        /// 卡片 / 输入框描边：outline-variant（MD 标准框线角色）
        static let hairline = outlineVariant
        /// 输入控件描边：outline 降到 60%，比正文弱一档
        static let fieldOutline = outline.opacity(0.6)
        /// 图标名称在桌面背景上的可读性投影：scrim 40%
        static let textShadow = scrim.opacity(0.4)
    }

    // MARK: - 字号（MD typescale 角色 × macOS 桌面密度值）

    enum Font {
        private static func resolve(_ style: Md.TypeStyle, weight: SwiftUI.Font.Weight? = nil) -> SwiftUI.Font {
            .system(size: style.px, weight: weight ?? map(style.weight))
        }

        private static func map(_ weight: NSFont.Weight) -> SwiftUI.Font.Weight {
            switch weight {
            case .medium: return .medium
            case .semibold: return .semibold
            case .bold: return .bold
            default: return .regular
            }
        }

        /// 正文 13 / regular（body-medium 角色）
        static let body = resolve(Md.Typescale.bodyMedium)
        /// 控件标签 13 / medium（label-large 角色）
        static let bodyMedium = resolve(Md.Typescale.labelLarge)
        /// 强调正文 13 / semibold（首出现命中高亮用，600 在标准字重内）
        static let bodyStrong = resolve(Md.Typescale.bodyMedium, weight: .semibold)
        /// 辅助小字 11 / regular（label-medium 字号）
        static let small = resolve(Md.Typescale.labelMedium, weight: .regular)
        /// 辅助小字 11 / semibold
        static let smallStrong = resolve(Md.Typescale.labelMedium, weight: .semibold)
        /// 页头标题 15 / medium（title-medium 角色）
        static let title = resolve(Md.Typescale.titleMedium)
        /// 应用名标题 22 / medium（title-large 字号；桌面标题取强调字重）
        static let appTitle = resolve(Md.Typescale.titleLarge, weight: .medium)
        /// 按钮标签 13 / medium（label-large 角色）
        static let button = resolve(Md.Typescale.labelLarge)
        /// 行内图标 16（FD icon-md）
        static let icon = SwiftUI.Font.system(size: Fd.Layout.iconMd)
        /// 导航 / 标题行图标 18（FD icon-lg）
        static let iconLarge = SwiftUI.Font.system(size: Fd.Layout.iconLarge)
    }

    // MARK: - 桌面布局（MD 无对应角色的桌面密度 / 启动器专用几何）

    enum Layout {
        static let windowPadding = Fd.Layout.windowPadding
        static let detailGutter = Fd.Layout.detailGutter
        static let sectionGap = Fd.Layout.sectionGap
        static let cardCorner = Md.Shape.medium
        static let rowMinHeight = Fd.Layout.settingsRowHeight
        static let rowHorizontalPadding = Md.Spacing.space16
        static let rowVerticalPadding = Md.Spacing.space4
        static let blockVerticalPadding = Md.Spacing.space12
        static let stackGap = Md.Spacing.space8
        static let hairline = Fd.Layout.hairline
        static let segmentedHeight = Fd.Layout.segmentedHeight
        static let listRowHeight = Fd.Layout.listItemHeight

        /// 菜单栏下拉面板宽：MD menu 不规定宽度，按面板条目最长文案定 244
        static let menuPanelWidth: CGFloat = 244
        static let menuCorner = Md.Shape.medium
        static let menuPadding = Fd.Layout.menuPadding
        static let menuItemHeight = Fd.Layout.menuItemHeight
        static let menuItemCorner = Md.Shape.extraSmall
        static let menuItemPaddingHorizontal = Md.Spacing.space12

        /// 启动器搜索框：宽读 FD 桌面字段宽，高取桌面紧凑控件高（36），不改变既有网格行数
        static let searchFieldWidth = Fd.Layout.fieldWidth
        static let searchFieldHeight = Fd.Layout.buttonHeight
        static let searchFieldPaddingHorizontal = Md.Spacing.space16
        static let fieldGap = Md.Spacing.space8

        /// 背景预览区高 80：设置页演示用，MD 无预览组件
        static let previewHeight: CGFloat = 80
        /// 预览里的应用图标示意：取紧凑按钮高 36
        static let previewIconSize = Fd.Layout.buttonHeight
        /// 关于页应用图标：桌面图标展示尺寸，MD icon 角色是 24（工具栏刻度）
        static let aboutIconSize: CGFloat = 96
        /// 隐藏应用列表行图标：MD 默认图标尺寸 24
        static let listAppIconSize = Md.Component.iconSize
        /// 快捷键录制按钮最小宽：容纳最长快捷键文案，MD 无此控件
        static let hotkeyMinWidth: CGFloat = 110
        /// 百分比数值标签最小宽：等宽数字不抖动
        static let percentLabelMinWidth: CGFloat = 36
        /// 设置窗口默认尺寸：保持原窗口框架尺寸，内部改走 MD 布局
        static let settingsWindowWidth: CGFloat = 480
        static let settingsWindowHeight: CGFloat = 400

        /// 开关：MD 官方轨道 52×32 对 32 高的设置行过大，按桌面密度等比缩到
        /// 32×18、滑块 14、内缩 2（与 Web 端 fd 桌面密度一致）
        static let switchTrackWidth: CGFloat = 32
        static let switchTrackHeight: CGFloat = 18
        static let switchKnobSize: CGFloat = 14
        static let switchKnobInset: CGFloat = 2

        /// 页码圆点：启动器专用指示器，MD 无对应组件
        static let pageDotActiveSize: CGFloat = 14
        static let pageDotInactiveSize: CGFloat = 10
        static let pageDotHitSize: CGFloat = 24
        static let pageDotsSpacing = Md.Spacing.space12
        static let pageDotsVerticalPadding = Fd.Layout.sectionGap

        /// 设置页顶部标签栏
        static let tabBarPaddingHorizontal = Md.Spacing.space12
        static let tabBarPaddingVertical = Md.Spacing.space8
        static let tabItemPaddingHorizontal = Md.Spacing.space12
        static let tabItemGap = Md.Spacing.space4
    }
}
