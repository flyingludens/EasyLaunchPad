import SwiftUI
import UniformTypeIdentifiers

struct AppManageSettingsView: View {
    @EnvironmentObject private var catalog: AppCatalog

    var body: some View {
        VStack(alignment: .leading, spacing: Fd.Layout.sectionGap) {
            FdSection(title: "应用") {
                HStack(spacing: Md.Spacing.space12) {
                    FdButton(kind: .filled) {
                        addApp()
                    } label: {
                        HStack(spacing: Md.Spacing.space8) {
                            Image(systemName: "plus.circle")
                                .font(SwiftUITheme.Font.icon)
                            Text("添加应用…")
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, SwiftUITheme.Layout.rowHorizontalPadding)
                .padding(.vertical, Md.Spacing.space8)
            }
            FdSection(title: "隐藏的应用") {
                HiddenAppsList()
            }
        }
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.title = "添加应用到 EasyLaunchPad"
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.begin { response in
            guard response == .OK else { return }
            for url in panel.urls {
                catalog.addManual(url)
            }
        }
    }
}
