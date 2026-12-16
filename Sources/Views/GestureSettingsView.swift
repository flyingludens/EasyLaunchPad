import SwiftUI

struct GestureSettingsView: View {
    @EnvironmentObject private var settings: EasyLaunchPadSettings

    var body: some View {
        VStack(alignment: .leading, spacing: Fd.Layout.sectionGap) {
            FdSection(title: "触控板手势") {
                FdToggleRow(label: "滑动切换页面（两指/三指）", isOn: $settings.swipeEnabled)
                FdDivider()
                FdToggleRow(label: "捏合关闭", isOn: $settings.pinchEnabled)
                FdDivider()
                FdNote("提示：系统保留的四指缩合手势（Mission Control）无法被第三方应用捕获，请使用全局热键或窗口内手势。")
            }
        }
    }
}
