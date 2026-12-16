import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "-"
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "-"
    }

    var body: some View {
        VStack(spacing: Md.Spacing.space12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(
                    width: SwiftUITheme.Layout.aboutIconSize,
                    height: SwiftUITheme.Layout.aboutIconSize
                )
            Text("EasyLaunchPad")
                .font(SwiftUITheme.Font.appTitle)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurface)
            Text("版本 \(version) (\(build))")
                .font(SwiftUITheme.Font.body)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
            Text("© 2026 flyingludens")
                .font(SwiftUITheme.Font.small)
                .foregroundStyle(SwiftUITheme.ColorRole.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Fd.Layout.windowPadding)
    }
}
