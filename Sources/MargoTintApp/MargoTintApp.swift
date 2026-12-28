import SwiftUI
import AppKit
import MargoTintCore

final class MargoTintAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Ensure top-level menu bar headers (after OS-mandatory MargoTint menu) are sorted alphabetically.
        DispatchQueue.main.async {
            Self.sortMainMenuAlphabetically()
        }
    }

    @MainActor
    static func sortMainMenuAlphabetically() {
        guard let mainMenu = NSApp.mainMenu, mainMenu.items.count > 2 else { return }
        let appItem = mainMenu.items[0]
        let rest = Array(mainMenu.items.dropFirst())
        let sorted = rest.sorted {
            $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
        }
        mainMenu.removeAllItems()
        mainMenu.addItem(appItem)
        for item in sorted {
            mainMenu.addItem(item)
        }
    }
}

@main
struct MargoTintApp: App {
    @NSApplicationDelegateAdaptor(MargoTintAppDelegate.self) private var appDelegate
    @State private var appState = AppState()
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        Window("MargoTint", id: "main") {
            MainContentView()
                .environment(appState)
                .frame(minWidth: 680, minHeight: 480)
        }
        .defaultSize(width: 960, height: 640)
        .commands {
            // Place About MargoTint under the <App Name> menu (macOS standard; never in Help)
            CommandGroup(replacing: .appInfo) {
                Button("About MargoTint") {
                    openWindow(id: "about")
                }
            }

            // Single-instance Settings menu on the same menu bar row as Help
            CommandMenu("Settings") {
                Menu("Switch Light/Dark modes") {
                    ForEach(AppThemeMode.allCases, id: \.self) { mode in
                        Button(appState.settings.themeMode == mode ? "✓ \(mode.displayTitle)" : mode.displayTitle) {
                            appState.settings.themeMode = mode
                        }
                    }
                }
                Button(appState.settings.launchAtLogin ? "✓ Launch app at Login" : "Launch app at Login") {
                    appState.setLaunchAtLogin(!appState.settings.launchAtLogin)
                }
                Button("Shortcut Mapping") {
                    openWindow(id: "settings")
                }
                Divider()
                Button("Open Settings Window") {
                    openWindow(id: "settings")
                }
            }

            // Standardized Help menu: Search Help fixed at top, followed alphabetically by topics
            CommandGroup(replacing: .help) {
                Button("Search Help") {
                    appState.selectedHelpTopic = nil
                    openWindow(id: "help")
                }
                Divider()
                ForEach(HelpTopic.sortedAll) { topic in
                    Button(topic.rawValue) {
                        appState.selectedHelpTopic = topic
                        openWindow(id: "help")
                    }
                }
            }
        }

        Window("Settings", id: "settings") {
            SettingsView()
                .environment(appState)
                .frame(minWidth: 480, minHeight: 420)
        }
        .defaultSize(width: 960, height: 640)

        Window("Help", id: "help") {
            HelpView()
                .environment(appState)
                .frame(minWidth: 520, minHeight: 440)
        }
        .defaultSize(width: 600, height: 520)

        Window("About MargoTint", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
    }
}
