import CoreGraphics

/// 启动器全屏布局的固定尺寸。
///
/// 这些值被两处共用：视图里实际摆放搜索栏与网格，控制器里按可用高度推算
/// 每页行数。之前两处各写各的——控制器用 `窗口高度 - 120`，而视图实际占掉的是
/// 「搜索栏 92 + 上间距 60 + 下间距 90 = 242」，算出来的行数比放得下的多，
/// 最后一行被 `.clipped()` 切掉。
///
/// 实测：1440×900 屏、小图标时控制器算出 5 行，内容需要
/// `5 × 116 + 4 × 24 = 676`，而实际可用只有 `900 - 242 = 658`，
/// 溢出 18pt 正好把 34pt 的图标名切掉一半——与用户截图一致。
enum LaunchpadLayoutMetrics {
    /// 搜索栏距窗口顶部的距离。
    static let searchTopPadding: CGFloat = 56

    /// 搜索栏自身高度，与 `SearchBarView` 的 `frame(height:)` 同源。
    /// 取 FD 桌面紧凑控件高（36），不改变既有网格行数。
    static let searchBarHeight: CGFloat = Fd.Layout.buttonHeight

    /// 搜索栏与网格之间的间距。
    static let gridTopSpacing: CGFloat = 60

    /// 网格底部留白。页码圆点画在这一带（`padding(.bottom, 18)` + 圆点高度）。
    static let gridBottomSpacing: CGFloat = 90

    /// 除网格外，VStack 里被固定占掉的总高度。
    static var fixedChromeHeight: CGFloat {
        searchTopPadding + searchBarHeight + gridTopSpacing + gridBottomSpacing
    }

    /// 网格实际可用的高度。行数必须按这个值推算，否则最后一行会被裁掉。
    static func gridAvailableHeight(forWindowHeight height: CGFloat) -> CGFloat {
        max(0, height - fixedChromeHeight)
    }

    /// 按窗口尺寸推算网格布局（列数 × 行数）。
    ///
    /// 行数必须用 `gridAvailableHeight` 推算，不能用窗口高度减一个拍出来的数：
    /// 视图里搜索栏与上下间距共占掉 `fixedChromeHeight`，多算出来的那一行
    /// 会被 `GridPageView` 的 `.clipped()` 裁掉，表现为最后一行图标名被切一半。
    static func gridLayout(
        forWindowSize size: CGSize,
        level: IconSizeLevel
    ) -> GridLayout {
        GridLayout.layout(
            for: CGSize(
                width: size.width,
                height: gridAvailableHeight(forWindowHeight: size.height)
            ),
            itemWidth: level.gridItemWidth,
            itemHeight: level.gridItemHeight
        )
    }

    /// 给定布局与尺寸级别，网格内容实际占用的高度（含行间距）。
    /// 用于校验布局是否放得下，也是测试的断言依据。
    static func contentHeight(for layout: GridLayout, level: IconSizeLevel) -> CGFloat {
        guard layout.rows > 0 else { return 0 }
        return CGFloat(layout.rows) * level.tileHeight
            + CGFloat(layout.rows - 1) * level.spacing
    }
}
