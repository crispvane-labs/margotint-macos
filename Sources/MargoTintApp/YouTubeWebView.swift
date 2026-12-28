import SwiftUI
import WebKit
import MargoTintCore

@MainActor
final class YouTubeWebController: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    weak var webView: WKWebView?
    weak var appState: AppState?

    private static let scriptFiles = [
        "selectors",
        "settingsGuard",
        "captionBounds",
        "captionStyler",
        "resizableBox",
        "macosBridge"
    ]

    func makeConfiguration() -> WKWebViewConfiguration {
        let config = WKWebViewConfiguration()
        config.preferences.isElementFullscreenEnabled = true
        config.allowsAirPlayForMediaPlayback = true

        let ucc = WKUserContentController()
        ucc.add(self, name: "margotintBridge")

        for name in Self.scriptFiles {
            if let url = Bundle.module.url(forResource: name, withExtension: "js", subdirectory: "Resources/WebEngine"),
               let source = try? String(contentsOf: url, encoding: .utf8) {
                let script = WKUserScript(
                    source: source,
                    injectionTime: .atDocumentEnd,
                    forMainFrameOnly: true
                )
                ucc.addUserScript(script)
            }
        }
        config.userContentController = ucc
        return config
    }

    func load(url: URL) {
        guard YouTubeURLFilter.isAllowedTopLevelURL(url) else { return }
        webView?.load(URLRequest(url: url))
    }

    func goBack() { webView?.goBack() }
    func goForward() { webView?.goForward() }
    func reload() { webView?.reload() }

    func pushSettings(_ settings: MargoTintSettings) {
        guard let webView,
              let json = WebEngineSettingsPayload(from: settings).toJSONString() else {
            return
        }
        let js = "window.__MARGOTINT_MACOS__?.applySettings(\(json));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    func clampFontSize(_ requestedPx: Int, completion: @escaping @MainActor (Int, Bool) -> Void) {
        guard let webView else {
            let fallback = min(MargoTintSettings.maxFontSizePx, max(MargoTintSettings.minFontSizePx, requestedPx))
            completion(fallback, fallback < requestedPx)
            return
        }
        let js = "window.__MARGOTINT_MACOS__?.clampFontSize(\(requestedPx));"
        webView.evaluateJavaScript(js) { result, _ in
            Task { @MainActor in
                if let dict = result as? [String: Any],
                   let fitted = dict["fittedPx"] as? NSNumber {
                    let clamped = (dict["clamped"] as? Bool) ?? (fitted.intValue < requestedPx)
                    completion(fitted.intValue, clamped)
                } else {
                    let maxPx = self.appState?.liveMaxFontSizePx ?? 48
                    let fitted = min(maxPx, max(MargoTintSettings.minFontSizePx, requestedPx))
                    completion(fitted, fitted < requestedPx)
                }
            }
        }
    }

    // MARK: - WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
    ) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel)
            return
        }
        // Allow subframes (e.g., YouTube player internals); restrict top-level frame to YouTube HTTPS
        if navigationAction.targetFrame?.isMainFrame == true {
            if YouTubeURLFilter.isAllowedTopLevelURL(url) {
                decisionHandler(.allow)
            } else {
                decisionHandler(.cancel)
            }
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let currentURL = webView.url?.absoluteString {
            appState?.urlInputText = currentURL
        }
        if let settings = appState?.settings {
            pushSettings(settings)
        }
    }

    // MARK: - WKScriptMessageHandler

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "margotintBridge",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            return
        }

        if type == "boundsUpdated",
           let maxPx = body["maxFontSizePx"] as? NSNumber {
            appState?.liveMaxFontSizePx = max(MargoTintSettings.minFontSizePx, maxPx.intValue)
        } else if type == "boxCommitted",
                  let box = body["captionBox"] as? [String: Any],
                  let left = box["leftPct"] as? Double,
                  let top = box["topPct"] as? Double,
                  let width = box["widthPct"] as? Double,
                  let height = box["heightPct"] as? Double {
            appState?.updateBoxFromWeb(
                CaptionBoxLayout(leftPct: left, topPct: top, widthPct: width, heightPct: height)
            )
        }
    }
}

struct YouTubeWebView: NSViewRepresentable {
    let controller: YouTubeWebController
    let initialURL: URL

    func makeNSView(context: Context) -> WKWebView {
        let config = controller.makeConfiguration()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = controller
        webView.allowsBackForwardNavigationGestures = true
        controller.webView = webView
        webView.load(URLRequest(url: initialURL))
        return webView
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        // State pushed explicitly through YouTubeWebController.pushSettings(_:)
    }
}
