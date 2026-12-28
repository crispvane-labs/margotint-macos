import XCTest
@testable import MargoTintCore

final class MargoTintCoreTests: XCTestCase {
    func testSettingsSanitizationAndDefaults() {
        let def = MargoTintSettings.default
        XCTAssertEqual(def.fontFamily, .proportionalSans)
        XCTAssertEqual(def.themeMode, .auto)
        XCTAssertEqual(def.launchAtLogin, false)
        XCTAssertEqual(def.shortcuts, .unassigned)
        XCTAssertNil(def.shortcuts.toggleStyling)
        XCTAssertNil(def.shortcuts.toggleCaptionBox)
        XCTAssertNil(def.shortcuts.toggleMaxFontSize)

        let dirty = MargoTintSettings(
            backgroundColor: "red; } body {}",
            backgroundOpacityPct: 33,
            fontColor: "#ffff00",
            fontOpacityPct: 0,
            fontSizePx: 6,
            outlineColor: "not-a-color",
            outlineThicknessPx: 99.0
        )
        XCTAssertEqual(dirty.backgroundColor, "#000000")
        XCTAssertEqual(dirty.backgroundOpacityPct, 75)
        XCTAssertEqual(dirty.fontColor, "#FFFF00")
        XCTAssertEqual(dirty.fontOpacityPct, 100)
        XCTAssertEqual(dirty.fontSizePx, 14)
        XCTAssertEqual(dirty.outlineColor, "#000000")
        XCTAssertEqual(dirty.outlineThicknessPx, 18.0)
    }

    func testFontFamiliesSortedAlphabeticallyWithDyslexiaFonts() {
        let titles = CaptionFontFamily.sortedAll.map(\.displayTitle)
        let expectedSorted = titles.sorted {
            $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
        }
        XCTAssertEqual(titles, expectedSorted)
        XCTAssertTrue(titles.contains("Dyslexie"))
        XCTAssertTrue(titles.contains("OpenDyslexic"))
    }

    func testSettingsStorePersistence() {
        let suiteName = "margotint.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SettingsStore(defaults: defaults)
        var settings = store.load()
        settings.themeMode = .dark
        settings.fontFamily = .opendyslexic
        settings.outlineThicknessPx = 12.5
        settings.fontSizePx = 36
        store.save(settings)

        let reloaded = store.load()
        XCTAssertEqual(reloaded, settings)
    }

    func testBooleanSearchParserOperatorsAndReDoSImmunity() {
        let topics = [
            "Features and Usage guide outline colour and OpenDyslexic font",
            "Privacy & Security zero-PII local UserDefaults storage",
            "Legal & Licenses open-source trademark notice"
        ]

        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("outline AND opendyslexic")).count, 1)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("privacy OR trademark")).count, 2)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("local NOT outline")).count, 1)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("(privacy OR legal) AND (zero-PII OR trademark)")).count, 2)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("\"Usage guide\"")).count, 1)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("outlin*")).count, 1)
        XCTAssertEqual(topics.filter(BooleanSearchParser.compile("colo?r")).count, 1)

        // Linear-time wildcard immunity
        let start = Date()
        let redosMatcher = BooleanSearchParser.compile(String(repeating: "*a", count: 40) + "!")
        XCTAssertFalse(redosMatcher(String(repeating: "a", count: 300)))
        XCTAssertLessThan(Date().timeIntervalSince(start), 0.5)
    }

    func testWindowLayoutStoreMultiMonitorPersistenceAndFallback() {
        let suiteName = "margotint.window.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = WindowLayoutStore(defaults: defaults)
        let externalFrame = SavedWindowFrame(
            rect: CGRect(x: 2000, y: 120, width: 960, height: 640),
            screenName: "External Display"
        )
        store.save(externalFrame, for: "main")
        XCTAssertEqual(store.load(for: "main"), externalFrame)

        // When external monitor is disconnected, clamp safely to primary display
        let primaryOnly = [CGRect(x: 0, y: 0, width: 1512, height: 982)]
        let clamped = WindowLayoutStore.clampRect(externalFrame.cgRect, toAvailableScreens: primaryOnly)
        XCTAssertGreaterThanOrEqual(clamped.minX, 0)
        XCTAssertLessThanOrEqual(clamped.maxX, 1512)
        XCTAssertEqual(clamped.width, 960)
        XCTAssertEqual(clamped.height, 640)
    }

    func testYouTubeURLFilterAllowsOnlyHTTPSYouTubeAndVideoIDs() {
        // Empty input resolves to YouTube home
        XCTAssertEqual(
            YouTubeURLFilter.normalizeUserInput("   "),
            YouTubeURLFilter.defaultHomeURL
        )

        // Bare 11-char video ID
        XCTAssertEqual(
            YouTubeURLFilter.normalizeUserInput("dQw4w9WgXcQ")?.absoluteString,
            "https://www.youtube.com/watch?v=dQw4w9WgXcQ"
        )

        // Full HTTPS YouTube & short youtu.be URLs
        XCTAssertEqual(
            YouTubeURLFilter.normalizeUserInput("https://www.youtube.com/watch?v=dQw4w9WgXcQ")?.host,
            "www.youtube.com"
        )
        XCTAssertEqual(
            YouTubeURLFilter.normalizeUserInput("youtu.be/dQw4w9WgXcQ")?.absoluteString,
            "https://youtu.be/dQw4w9WgXcQ"
        )
        XCTAssertEqual(
            YouTubeURLFilter.normalizeUserInput("m.youtube.com/watch?v=dQw4w9WgXcQ")?.host,
            "m.youtube.com"
        )

        // Reject insecure HTTP, javascript:, data:, file:, and non-YouTube hosts
        XCTAssertNil(YouTubeURLFilter.normalizeUserInput("http://www.youtube.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertNil(YouTubeURLFilter.normalizeUserInput("javascript:alert(1)"))
        XCTAssertNil(YouTubeURLFilter.normalizeUserInput("https://example.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertNil(YouTubeURLFilter.normalizeUserInput("https://evil-youtube.com/watch?v=dQw4w9WgXcQ"))
        XCTAssertNil(YouTubeURLFilter.normalizeUserInput("file:///etc/passwd"))
    }

    func testWebEngineSettingsPayloadMatchesSchemaV2() throws {
        var settings = MargoTintSettings.default
        settings.enabled = true
        settings.backgroundColor = "#112233"
        settings.backgroundOpacityPct = 50
        settings.fontFamily = .opendyslexic
        settings.fontSizePx = 42
        settings.characterEdgeStyle = .raised
        settings.outlineEnabled = false
        settings.outlineColor = "#FFFF00"
        settings.outlineThicknessPx = 18.0
        settings.maxFontSizeToBox = true
        settings.captionBox = CaptionBoxLayout(leftPct: 0.1, topPct: 0.6, widthPct: 0.8, heightPct: 0.3)

        let payload = WebEngineSettingsPayload(from: settings)
        let jsonString = try XCTUnwrap(payload.toJSONString())
        let data = try XCTUnwrap(jsonString.data(using: .utf8))
        let dict = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(dict["schemaVersion"] as? Int, 2)
        XCTAssertEqual(dict["enabled"] as? Bool, true)
        XCTAssertEqual(dict["backgroundColor"] as? String, "#112233")
        XCTAssertEqual(dict["backgroundOpacityPct"] as? Int, 50)
        XCTAssertEqual(dict["fontFamily"] as? String, "opendyslexic")
        XCTAssertEqual(dict["fontSizePx"] as? Int, 42)
        XCTAssertEqual(dict["characterEdgeStyle"] as? String, "raised")
        XCTAssertEqual(dict["outlineEnabled"] as? Bool, false)
        XCTAssertEqual(dict["outlineColor"] as? String, "#FFFF00")
        XCTAssertEqual(dict["outlineThicknessPx"] as? Double, 18.0)
        XCTAssertEqual(dict["maxFontSizeToBox"] as? Bool, true)

        let box = try XCTUnwrap(dict["captionBox"] as? [String: Double])
        XCTAssertEqual(box["leftPct"], 0.1)
        XCTAssertEqual(box["topPct"], 0.6)
        XCTAssertEqual(box["widthPct"], 0.8)
        XCTAssertEqual(box["heightPct"], 0.3)
    }
}
