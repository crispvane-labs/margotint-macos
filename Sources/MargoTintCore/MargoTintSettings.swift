import Foundation

public enum AppThemeMode: String, Codable, CaseIterable, Sendable {
    case auto
    case light
    case dark

    public var displayTitle: String {
        switch self {
        case .auto: return "Auto mode"
        case .light: return "Light mode"
        case .dark: return "Dark mode"
        }
    }
}

public enum CaptionFontFamily: String, Codable, CaseIterable, Sendable {
    case casual
    case cursive
    case dyslexie
    case monospacedSans = "monospaced-sans"
    case monospacedSerif = "monospaced-serif"
    case opendyslexic
    case proportionalSans = "proportional-sans"
    case proportionalSerif = "proportional-serif"
    case smallCaps = "small-caps"

    public var displayTitle: String {
        switch self {
        case .casual: return "Casual"
        case .cursive: return "Cursive"
        case .dyslexie: return "Dyslexie"
        case .monospacedSans: return "Monospaced Sans-Serif"
        case .monospacedSerif: return "Monospaced Serif"
        case .opendyslexic: return "OpenDyslexic"
        case .proportionalSans: return "Proportional Sans-Serif"
        case .proportionalSerif: return "Proportional Serif"
        case .smallCaps: return "Small Capitals"
        }
    }

    /// Alphabetically sorted list of all font families.
    public static var sortedAll: [CaptionFontFamily] {
        allCases.sorted { $0.displayTitle.localizedCaseInsensitiveCompare($1.displayTitle) == .orderedAscending }
    }
}

public enum CharacterEdgeStyle: String, Codable, CaseIterable, Sendable {
    case none
    case dropShadow = "drop-shadow"
    case raised
    case depressed

    public var displayTitle: String {
        switch self {
        case .none: return "None"
        case .dropShadow: return "Drop shadow"
        case .raised: return "Raised"
        case .depressed: return "Depressed"
        }
    }
}

public struct CaptionBoxLayout: Codable, Equatable, Sendable {
    public var leftPct: Double
    public var topPct: Double
    public var widthPct: Double
    public var heightPct: Double

    public static let `default` = CaptionBoxLayout(
        leftPct: 0.15,
        topPct: 0.72,
        widthPct: 0.70,
        heightPct: 0.22
    )

    public init(leftPct: Double, topPct: Double, widthPct: Double, heightPct: Double) {
        let clampedW = min(1.0, max(0.01, widthPct.isFinite ? widthPct : 0.70))
        let clampedH = min(1.0, max(0.01, heightPct.isFinite ? heightPct : 0.22))
        let clampedL = min(max(0.0, 1.0 - clampedW), max(0.0, leftPct.isFinite ? leftPct : 0.15))
        let clampedT = min(max(0.0, 1.0 - clampedH), max(0.0, topPct.isFinite ? topPct : 0.72))
        self.leftPct = (clampedL * 10_000).rounded() / 10_000
        self.topPct = (clampedT * 10_000).rounded() / 10_000
        self.widthPct = (clampedW * 10_000).rounded() / 10_000
        self.heightPct = (clampedH * 10_000).rounded() / 10_000
    }
}

/// User-assigned shortcut map. All shortcut keys are unassigned (nil) by default.
public struct ShortcutMapping: Codable, Equatable, Sendable {
    public var toggleStyling: String?
    public var toggleCaptionBox: String?
    public var toggleMaxFontSize: String?

    public static let unassigned = ShortcutMapping(
        toggleStyling: nil,
        toggleCaptionBox: nil,
        toggleMaxFontSize: nil
    )

    public init(
        toggleStyling: String? = nil,
        toggleCaptionBox: String? = nil,
        toggleMaxFontSize: String? = nil
    ) {
        self.toggleStyling = Self.sanitizeShortcut(toggleStyling)
        self.toggleCaptionBox = Self.sanitizeShortcut(toggleCaptionBox)
        self.toggleMaxFontSize = Self.sanitizeShortcut(toggleMaxFontSize)
    }

    public static func sanitizeShortcut(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              trimmed.count <= 24 else {
            return nil
        }
        return trimmed
    }
}

public struct MargoTintSettings: Codable, Equatable, Sendable {
    public static let minOutlineThicknessPx: Double = 0.0
    public static let maxOutlineThicknessPx: Double = 18.0
    public static let minFontSizePx: Int = 14
    public static let maxFontSizePx: Int = 120
    public static let allowedBackgroundOpacities: [Int] = [0, 25, 50, 75, 100]
    public static let allowedFontOpacities: [Int] = [25, 50, 75, 100]

    public var enabled: Bool
    // Background & Box
    public var backgroundColor: String
    public var backgroundOpacityPct: Int
    public var roundedBackgroundEnabled: Bool
    public var captionBox: CaptionBoxLayout
    public var maxFontSizeToBox: Bool
    public var windowColor: String
    public var windowOpacityPct: Int
    // Font & Size
    public var fontColor: String
    public var fontFamily: CaptionFontFamily
    public var fontOpacityPct: Int
    public var fontSizePx: Int?
    // Outline & Edge
    public var characterEdgeStyle: CharacterEdgeStyle
    public var outlineEnabled: Bool
    public var outlineColor: String
    public var outlineThicknessPx: Double
    // macOS App Settings
    public var themeMode: AppThemeMode
    public var launchAtLogin: Bool
    public var shortcuts: ShortcutMapping

    public static let `default` = MargoTintSettings(
        enabled: true,
        backgroundColor: "#000000",
        backgroundOpacityPct: 75,
        roundedBackgroundEnabled: true,
        captionBox: .default,
        maxFontSizeToBox: false,
        windowColor: "#000000",
        windowOpacityPct: 0,
        fontColor: "#FFFFFF",
        fontFamily: .proportionalSans,
        fontOpacityPct: 100,
        fontSizePx: nil,
        characterEdgeStyle: .none,
        outlineEnabled: true,
        outlineColor: "#000000",
        outlineThicknessPx: 1.5,
        themeMode: .auto,
        launchAtLogin: false,
        shortcuts: .unassigned
    )

    public init(
        enabled: Bool = true,
        backgroundColor: String = "#000000",
        backgroundOpacityPct: Int = 75,
        roundedBackgroundEnabled: Bool = true,
        captionBox: CaptionBoxLayout = .default,
        maxFontSizeToBox: Bool = false,
        windowColor: String = "#000000",
        windowOpacityPct: Int = 0,
        fontColor: String = "#FFFFFF",
        fontFamily: CaptionFontFamily = .proportionalSans,
        fontOpacityPct: Int = 100,
        fontSizePx: Int? = nil,
        characterEdgeStyle: CharacterEdgeStyle = .none,
        outlineEnabled: Bool = true,
        outlineColor: String = "#000000",
        outlineThicknessPx: Double = 1.5,
        themeMode: AppThemeMode = .auto,
        launchAtLogin: Bool = false,
        shortcuts: ShortcutMapping = .unassigned
    ) {
        self.enabled = enabled
        self.backgroundColor = Self.sanitizeHexColor(backgroundColor, fallback: "#000000")
        self.backgroundOpacityPct = Self.allowedBackgroundOpacities.contains(backgroundOpacityPct) ? backgroundOpacityPct : 75
        self.roundedBackgroundEnabled = roundedBackgroundEnabled
        self.captionBox = CaptionBoxLayout(
            leftPct: captionBox.leftPct,
            topPct: captionBox.topPct,
            widthPct: captionBox.widthPct,
            heightPct: captionBox.heightPct
        )
        self.maxFontSizeToBox = maxFontSizeToBox
        self.windowColor = Self.sanitizeHexColor(windowColor, fallback: "#000000")
        self.windowOpacityPct = Self.allowedBackgroundOpacities.contains(windowOpacityPct) ? windowOpacityPct : 0
        self.fontColor = Self.sanitizeHexColor(fontColor, fallback: "#FFFFFF")
        self.fontFamily = fontFamily
        self.fontOpacityPct = Self.allowedFontOpacities.contains(fontOpacityPct) ? fontOpacityPct : 100
        if let size = fontSizePx {
            self.fontSizePx = min(Self.maxFontSizePx, max(Self.minFontSizePx, size))
        } else {
            self.fontSizePx = nil
        }
        self.characterEdgeStyle = characterEdgeStyle
        let rawOutline = outlineThicknessPx.isFinite ? outlineThicknessPx : 1.5
        let clampedOutline = min(Self.maxOutlineThicknessPx, max(Self.minOutlineThicknessPx, rawOutline))
        self.outlineThicknessPx = ((clampedOutline / 0.5).rounded() * 0.5)
        self.outlineEnabled = outlineEnabled
        self.outlineColor = Self.sanitizeHexColor(outlineColor, fallback: "#000000")
        self.themeMode = themeMode
        self.launchAtLogin = launchAtLogin
        self.shortcuts = shortcuts
    }

    public static func sanitizeHexColor(_ value: String, fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count == 7, trimmed.hasPrefix("#") else { return fallback }
        let hexPart = trimmed.dropFirst()
        guard hexPart.allSatisfy({ ("0"..."9").contains($0) || ("a"..."f").contains($0) || ("A"..."F").contains($0) }) else {
            return fallback
        }
        return trimmed.uppercased()
    }
}

public final class SettingsStore: @unchecked Sendable {
    public static let storageKey = "margotint_macos_settings_v1"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> MargoTintSettings {
        guard let data = defaults.data(forKey: Self.storageKey),
              let decoded = try? JSONDecoder().decode(MargoTintSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func save(_ settings: MargoTintSettings) {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }
}
