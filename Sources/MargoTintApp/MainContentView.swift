import SwiftUI
import AppKit
import MargoTintCore

struct MainContentView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        VStack(spacing: 0) {
            // Top bar with monochrome top-right gearshape.fill button toggling Settings window
            HStack(spacing: 12) {
                Text("MargoTint")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(palette.foreground)

                Spacer()

                MonochromeButton(
                    appState.settings.enabled ? "Active" : "Paused",
                    isActive: appState.settings.enabled
                ) {
                    appState.settings.enabled.toggle()
                }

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
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(palette.background)

            Rectangle()
                .fill(palette.foreground)
                .frame(height: 2)

            // Main content body (Slice 1 shell — Slice 2 wires WKWebView YouTube player + live engine)
            VStack(alignment: .leading, spacing: 16) {
                Text("MargoTint for macOS — Slice 1 Shell")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(palette.foreground)

                Text("Zero-PII local-first macOS desktop app scaffold with monochrome Light/Dark/Auto modes, alphabetized menu bar, persistent multi-monitor window restoration, Settings (with Shortcut Mapping & Launch at Login), and Boolean Help search.")
                    .font(.system(size: 13))
                    .foregroundStyle(palette.foreground)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Active Configuration")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.foreground)
                    Text("Theme: \(appState.settings.themeMode.displayTitle)")
                    Text("Outline: \(appState.settings.outlineEnabled ? String(format: "%.1f px (%@)", appState.settings.outlineThicknessPx, appState.settings.outlineColor) : "Off")")
                    Text("Font Family: \(appState.settings.fontFamily.displayTitle)")
                    Text("Caption Box: \(appState.settings.roundedBackgroundEnabled ? "On (\(appState.settings.backgroundOpacityPct)%)" : "Off")")
                }
                .font(.system(size: 13))
                .foregroundStyle(palette.foreground)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 2)
                )

                Text("Next (Slice 2): Embedded YouTube player + live MargoTint caption styling, resizable box, and full controls.")
                    .font(.system(size: 12))
                    .foregroundStyle(palette.foreground)

                Spacer()
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(palette.background)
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
