import SwiftUI
import AppKit
import ServiceManagement
import MargoTintCore

public enum HelpTopic: String, CaseIterable, Identifiable, Sendable {
    case featuresAndUsage = "Features and Usage guide"
    case legalAndLicenses = "Legal & Licenses"
    case privacyAndSecurity = "Privacy & Security"
    case reportAConcern = "Report a Concern"
    case thirdPartyNotices = "Third Party Notices & Consent"

    public var id: String { rawValue }

    /// Alphabetically sorted Help topics (excluding About, which belongs under MargoTint menu on macOS).
    public static var sortedAll: [HelpTopic] {
        allCases.sorted { $0.rawValue.localizedCaseInsensitiveCompare($1.rawValue) == .orderedAscending }
    }

    public var bodyText: String {
        switch self {
        case .featuresAndUsage:
            return "MargoTint for macOS is a standalone YouTube caption customizer with monochrome Light/Dark/Auto modes, resizable caption box borders, corner drag repositioning, Outline thickness up to 18.0 px, OpenDyslexic & Dyslexie font styles, and em-scaled Character Edge Styles."
        case .legalAndLicenses:
            return "MargoTint is an independent macOS application and is not affiliated with, endorsed by, or sponsored by YouTube or Google LLC. Provided under open-source MIT license terms with brand assets reserved."
        case .privacyAndSecurity:
            return "Zero-PII local-first architecture: MargoTint collects no personal data, watch history, or analytics. All preferences and window layouts stay strictly on your Mac in local UserDefaults."
        case .reportAConcern:
            return "Report bugs, accessibility feedback, or security concerns via the official project documentation and support portal on crispvanelabs.com."
        case .thirdPartyNotices:
            return "MargoTint uses zero external runtime third-party packages and bundles no proprietary font binaries. OpenDyslexic and Dyslexie reference fonts installed locally on your Mac. YouTube is a trademark of Google LLC."
        }
    }
}

@MainActor
@Observable
final class AppState {
    let settingsStore: SettingsStore
    let windowLayoutStore: WindowLayoutStore
    let webController: YouTubeWebController

    var settings: MargoTintSettings {
        didSet {
            settingsStore.save(settings)
            applyAppearance()
            if !suppressWebPush {
                webController.pushSettings(settings)
            }
        }
    }

    var selectedHelpTopic: HelpTopic? = nil
    var helpSearchQuery: String = ""
    var launchAtLoginStatus: String = ""
    var isSettingsWindowOpen: Bool = false
    var showControlsSidebar: Bool = true
    var urlInputText: String = YouTubeURLFilter.defaultHomeURL.absoluteString
    var urlErrorNotice: String = ""
    var liveMaxFontSizePx: Int = 48

    private var suppressWebPush = false

    init(
        settingsStore: SettingsStore = SettingsStore(),
        windowLayoutStore: WindowLayoutStore = WindowLayoutStore()
    ) {
        self.settingsStore = settingsStore
        self.windowLayoutStore = windowLayoutStore
        self.webController = YouTubeWebController()
        self.settings = settingsStore.load()
        self.webController.appState = self
        applyAppearance()
    }

    func updateBoxFromWeb(_ box: CaptionBoxLayout) {
        suppressWebPush = true
        settings.captionBox = box
        suppressWebPush = false
    }

    func navigateToUserURL() {
        if let url = YouTubeURLFilter.normalizeUserInput(urlInputText) {
            urlErrorNotice = ""
            urlInputText = url.absoluteString
            webController.load(url: url)
        } else {
            urlErrorNotice = "Enter a valid youtube.com URL or 11-character YouTube video ID."
        }
    }

    func applyAppearance() {
        guard let app = NSApp else { return }
        switch settings.themeMode {
        case .auto:
            app.appearance = nil
        case .light:
            app.appearance = NSAppearance(named: .aqua)
        case .dark:
            app.appearance = NSAppearance(named: .darkAqua)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        settings.launchAtLogin = enabled
        do {
            if enabled {
                try SMAppService.mainApp.register()
                launchAtLoginStatus = "Launch at Login enabled."
            } else {
                try SMAppService.mainApp.unregister()
                launchAtLoginStatus = "Launch at Login disabled."
            }
        } catch {
            launchAtLoginStatus = "Saved preference (macOS requires a signed .app bundle in Applications to register Login Items)."
        }
    }

    func resetAllSettings() {
        settings = .default
        launchAtLoginStatus = ""
    }
}
