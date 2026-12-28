# MargoTint for macOS

**MargoTint for macOS** is a standalone native SwiftUI desktop app (`macOS 14.0+`) for customizing YouTube closed captions in an embedded `WKWebView` YouTube player.

## Key Features

- **Background & Box:** Resizable caption box clamped inside the YouTube video frame (hover-only alternating black-and-white dotted border, auto-hidden in fullscreen; 4 borders resize with double-headed arrows; 4 corners reposition with a hand cursor), background colour, background opacity (`0%–100%`), rounded corners toggle, and window colour/opacity.
- **Font & Size:** 9 alphabetically sorted font families including **Dyslexie** and **OpenDyslexic** (default: **Proportional Sans-Serif**), font colour and opacity, digits-only **Font Size** (`Enter px`) with `14 px` readability floor and automatic box/frame max clamping, **Max Font Size** fill toggle, and fixed-size top-left page-turning caption flow.
- **Outline & Edge:** Outline toggle (`None` immediately left of `Black`), customizable outline colour, outline thickness up to `18.0 px` (`0.5 px` steps), and em-scaled **Character Edge Style** (`None`, `Drop shadow`, `Raised`, `Depressed`).
- **Native macOS Experience:** High-contrast monochrome Light, Dark, and Auto appearance modes, alphabetized menu bar, single-instance Settings window, Boolean `Search Help`, optional `Launch app at Login`, unassigned-by-default Shortcut Mapping, and durable multi-monitor window layout restoration.
- **Privacy & Least Privilege:** App Sandbox enabled with only `com.apple.security.app-sandbox` and `com.apple.security.network.client`. All preferences stay local in `UserDefaults`.

## Requirements

- macOS 14.0 (Sonoma) or later
- Xcode / Swift 6.0+ toolchain

## Development & Build

```bash
# Run unit tests
swift test

# Run debug app directly
swift run MargoTint

# Build Release, App Sandbox-enabled MargoTint.app
bash scripts/build_macos_app.sh
```

The Release app bundle is written to `dist/macos/MargoTint.app`.

## Documentation & Policies

- [Privacy Policy](docs/PRIVACY.md)
- [Security Policy](SECURITY.md)
- [Trademark Notice](docs/TRADEMARK_NOTICE.md)
- [Third-Party Notices](docs/THIRD_PARTY_NOTICES.md)
- Public project portal: https://www.crispvanelabs.com/margotint

## License

MIT License — see [LICENSE](LICENSE).
