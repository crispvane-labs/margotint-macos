import SwiftUI
import MargoTintCore

struct SettingsView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showShortcutEditor = false

    var body: some View {
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Settings")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(palette.foreground)

                // Switch Light/Dark modes (including Auto mode)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Switch Light/Dark modes")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.foreground)

                    HStack(spacing: 10) {
                        ForEach(AppThemeMode.allCases, id: \.self) { mode in
                            MonochromeButton(
                                mode.displayTitle,
                                isActive: appState.settings.themeMode == mode,
                                fullWidth: true
                            ) {
                                appState.settings.themeMode = mode
                            }
                        }
                    }
                }
                .padding(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 2)
                )

                // Launch app at Login
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Launch app at Login")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(palette.foreground)
                        Spacer()
                        MonochromeButton(
                            appState.settings.launchAtLogin ? "Enabled" : "Off",
                            isActive: appState.settings.launchAtLogin
                        ) {
                            appState.setLaunchAtLogin(!appState.settings.launchAtLogin)
                        }
                    }

                    if !appState.launchAtLoginStatus.isEmpty {
                        Text(appState.launchAtLoginStatus)
                            .font(.system(size: 12))
                            .foregroundStyle(palette.foreground)
                    }
                }
                .padding(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 2)
                )

                // Shortcut Mapping (all unassigned by default)
                VStack(alignment: .leading, spacing: 10) {
                    Text("Keyboard Shortcuts")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(palette.foreground)

                    Text("All shortcut keys are unassigned by default. Click Shortcut Mapping to assign custom shortcuts manually.")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.foreground)

                    MonochromeButton(
                        "Shortcut Mapping",
                        isActive: showShortcutEditor,
                        fullWidth: true
                    ) {
                        showShortcutEditor.toggle()
                    }

                    if showShortcutEditor {
                        VStack(alignment: .leading, spacing: 8) {
                            shortcutRow(
                                label: "Toggle Caption Styling",
                                value: Binding(
                                    get: { appState.settings.shortcuts.toggleStyling ?? "" },
                                    set: { appState.settings.shortcuts.toggleStyling = ShortcutMapping.sanitizeShortcut($0) }
                                ),
                                palette: palette
                            )
                            shortcutRow(
                                label: "Toggle Caption Box",
                                value: Binding(
                                    get: { appState.settings.shortcuts.toggleCaptionBox ?? "" },
                                    set: { appState.settings.shortcuts.toggleCaptionBox = ShortcutMapping.sanitizeShortcut($0) }
                                ),
                                palette: palette
                            )
                            shortcutRow(
                                label: "Toggle Max Font Size",
                                value: Binding(
                                    get: { appState.settings.shortcuts.toggleMaxFontSize ?? "" },
                                    set: { appState.settings.shortcuts.toggleMaxFontSize = ShortcutMapping.sanitizeShortcut($0) }
                                ),
                                palette: palette
                            )
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(14)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 2)
                )

                MonochromeButton("Reset All Settings", fullWidth: true) {
                    appState.resetAllSettings()
                }
            }
            .padding(20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.background)
        .onAppear { appState.isSettingsWindowOpen = true }
        .onDisappear { appState.isSettingsWindowOpen = false }
        .background(
            WindowPersistenceAccessor(
                windowID: "settings",
                matchMainOnFirstOpen: true,
                layoutStore: appState.windowLayoutStore
            )
        )
    }

    @ViewBuilder
    private func shortcutRow(label: String, value: Binding<String>, palette: MonochromePalette) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.foreground)
            Spacer()
            TextField("Unassigned", text: value)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .foregroundStyle(palette.foreground)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .frame(width: 140)
                .background(palette.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 1.5)
                )
        }
    }
}
