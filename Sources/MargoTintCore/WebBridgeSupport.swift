import Foundation

/// Strict YouTube URL normalization & navigation allowlist for the embedded WKWebView.
public enum YouTubeURLFilter {
    public static let defaultHomeURL = URL(string: "https://www.youtube.com/")!

    private static let allowedHosts: Set<String> = [
        "youtube.com",
        "www.youtube.com",
        "m.youtube.com",
        "youtu.be",
        "www.youtube-nocookie.com"
    ]

    /// Normalize user-entered YouTube URL or 11-character video ID into a safe HTTPS YouTube URL.
    public static func normalizeUserInput(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return defaultHomeURL }

        // Bare 11-character YouTube video ID
        if trimmed.count == 11,
           trimmed.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }) {
            return URL(string: "https://www.youtube.com/watch?v=\(trimmed)")
        }

        let withScheme = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: withScheme), isAllowedTopLevelURL(url) else {
            return nil
        }
        return url
    }

    public static func isAllowedTopLevelURL(_ url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), scheme == "https" else {
            return false
        }
        guard let host = url.host?.lowercased() else {
            return false
        }
        return allowedHosts.contains(host)
    }
}

/// JSON payload matching `src/content/settingsGuard.js` schema v2 exactly.
public struct WebEngineSettingsPayload: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let enabled: Bool
    public let backgroundColor: String
    public let backgroundOpacityPct: Int
    public let roundedBackgroundEnabled: Bool
    public let captionBox: CaptionBoxLayout
    public let maxFontSizeToBox: Bool
    public let windowColor: String
    public let windowOpacityPct: Int
    public let fontColor: String
    public let fontFamily: String
    public let fontOpacityPct: Int
    public let fontSizePx: Int?
    public let characterEdgeStyle: String
    public let outlineEnabled: Bool
    public let outlineColor: String
    public let outlineThicknessPx: Double
    public let themeMode: String

    public init(from settings: MargoTintSettings) {
        self.schemaVersion = 2
        self.enabled = settings.enabled
        self.backgroundColor = settings.backgroundColor
        self.backgroundOpacityPct = settings.backgroundOpacityPct
        self.roundedBackgroundEnabled = settings.roundedBackgroundEnabled
        self.captionBox = settings.captionBox
        self.maxFontSizeToBox = settings.maxFontSizeToBox
        self.windowColor = settings.windowColor
        self.windowOpacityPct = settings.windowOpacityPct
        self.fontColor = settings.fontColor
        self.fontFamily = settings.fontFamily.rawValue
        self.fontOpacityPct = settings.fontOpacityPct
        self.fontSizePx = settings.fontSizePx
        self.characterEdgeStyle = settings.characterEdgeStyle.rawValue
        self.outlineEnabled = settings.outlineEnabled
        self.outlineColor = settings.outlineColor
        self.outlineThicknessPx = settings.outlineThicknessPx
        self.themeMode = settings.themeMode.rawValue
    }

    public func toJSONString() -> String? {
        guard let data = try? JSONEncoder().encode(self) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}
