# Security Policy

## Security Architecture

MargoTint for macOS is designed with least-privilege sandboxing and local-only state:

- **App Sandbox:** Enabled (`com.apple.security.app-sandbox = true`) with only `com.apple.security.network.client = true` for loading HTTPS YouTube pages inside `WKWebView`. No filesystem, camera, microphone, contacts, or accessibility entitlements are requested.
- **Strict Top-Level URL Allowlist:** `YouTubeURLFilter` restricts top-level `WKWebView` navigation strictly to HTTPS YouTube hosts (`youtube.com`, `www.youtube.com`, `m.youtube.com`, `youtu.be`, `www.youtube-nocookie.com`) and rejects `http://`, `javascript:`, `file:`, and non-YouTube domains.
- **Input Sanitization:** All caption styling values are validated and clamped in both Swift (`MargoTintSettings`) and JavaScript (`settingsGuard.js`) before DOM style injection.
- **ReDoS-Safe Help Search:** `BooleanSearchParser` uses a linear-time iterative wildcard matcher instead of backtracking regular expressions.
- **Zero Telemetry & Zero Secrets:** The app embeds no API keys, analytics SDKs, or remote tracking endpoints.

## Reporting a Vulnerability

If you discover a security vulnerability, please report it privately via the project's GitHub Security Advisories or support portal at https://www.crispvanelabs.com/margotint. Please do not disclose unpatched vulnerabilities publicly before coordination.
