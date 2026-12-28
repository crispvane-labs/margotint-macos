import SwiftUI
import AppKit
import MargoTintCore

struct MainContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var bindable = appState
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        VStack(spacing: 0) {
            // Top monochrome toolbar: navigation, YouTube URL bar, Controls toggle, Active toggle, and top-right gearshape.fill
            HStack(spacing: 8) {
                Text("MargoTint")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(palette.foreground)

                MonochromeButton("←") { appState.webController.goBack() }
                MonochromeButton("→") { appState.webController.goForward() }
                MonochromeButton("↻") { appState.webController.reload() }
                MonochromeButton("Home") {
                    appState.urlInputText = YouTubeURLFilter.defaultHomeURL.absoluteString
                    appState.navigateToUserURL()
                }

                TextField("YouTube URL or video ID", text: $bindable.urlInputText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.foreground)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(palette.background)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(palette.foreground, lineWidth: 2)
                    )
                    .onSubmit { appState.navigateToUserURL() }

                MonochromeButton("Go") { appState.navigateToUserURL() }

                MonochromeButton(
                    "Controls",
                    isActive: appState.showControlsSidebar
                ) {
                    appState.showControlsSidebar.toggle()
                }

                MonochromeButton(
                    appState.settings.enabled ? "Active" : "Paused",
                    isActive: appState.settings.enabled
                ) {
                    appState.settings.enabled.toggle()
                }

                // Top-right monochrome gear button toggling Settings window cleanly
                Button {
                    toggleSettingsWindow()
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(appState.isSettingsWindowOpen ? palette.activeButtonFg : palette.buttonFg)
                        .frame(width: 32, height: 32)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(appState.isSettingsWindowOpen ? palette.activeButtonBg : palette.buttonBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(palette.foreground, lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Toggle Settings window")
                .help("Toggle Settings window")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(palette.background)

            if !appState.urlErrorNotice.isEmpty {
                Text(appState.urlErrorNotice)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.foreground)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(palette.background)
            }

            Rectangle()
                .fill(palette.foreground)
                .frame(height: 2)

            // Main Split: Embedded WKWebView YouTube Player + Collapsible Caption Controls Sidebar
            HStack(spacing: 0) {
                YouTubeWebView(
                    controller: appState.webController,
                    initialURL: YouTubeURLFilter.defaultHomeURL
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if appState.showControlsSidebar {
                    Rectangle()
                        .fill(palette.foreground)
                        .frame(width: 2)

                    CaptionControlsSidebar()
                        .environment(appState)
                }
            }
        }
        .background(palette.background)
        .background(
            WindowPersistenceAccessor(
                windowID: "main",
                matchMainOnFirstOpen: false,
                layoutStore: appState.windowLayoutStore
            )
        )
    }

    private func toggleSettingsWindow() {
        if let existing = NSApp.windows.first(where: { $0.identifier?.rawValue == "settings" && $0.isVisible }) {
            existing.close()
            appState.isSettingsWindowOpen = false
        } else {
            openWindow(id: "settings")
            appState.isSettingsWindowOpen = true
        }
    }
}
