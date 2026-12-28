import SwiftUI
import AppKit
import MargoTintCore

/// Bridges SwiftUI windows to NSWindow for durable multi-monitor size/position
/// persistence across restarts/reboots and first-open Settings dimension matching.
struct WindowPersistenceAccessor: NSViewRepresentable {
    let windowID: String
    let matchMainOnFirstOpen: Bool
    let layoutStore: WindowLayoutStore

    func makeCoordinator() -> Coordinator {
        Coordinator(
            windowID: windowID,
            matchMainOnFirstOpen: matchMainOnFirstOpen,
            layoutStore: layoutStore
        )
    }

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                context.coordinator.attach(to: window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async {
            if let window = nsView.window {
                context.coordinator.attach(to: window)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        let windowID: String
        let matchMainOnFirstOpen: Bool
        let layoutStore: WindowLayoutStore
        private weak var attachedWindow: NSWindow?
        private var observers: [NSObjectProtocol] = []

        init(windowID: String, matchMainOnFirstOpen: Bool, layoutStore: WindowLayoutStore) {
            self.windowID = windowID
            self.matchMainOnFirstOpen = matchMainOnFirstOpen
            self.layoutStore = layoutStore
        }

        isolated deinit {
            for obs in observers {
                NotificationCenter.default.removeObserver(obs)
            }
        }

        func attach(to window: NSWindow) {
            guard attachedWindow !== window else { return }
            attachedWindow = window

            let availableScreens = NSScreen.screens.map { $0.visibleFrame }

            if let saved = layoutStore.load(for: windowID) {
                let target = WindowLayoutStore.clampRect(saved.cgRect, toAvailableScreens: availableScreens)
                window.setFrame(target, display: true)
            } else if matchMainOnFirstOpen, let mainFrame = layoutStore.load(for: "main") {
                // First-open Settings window matches exact width & height of main app homepage window
                let sizedRect = CGRect(
                    x: window.frame.origin.x,
                    y: window.frame.origin.y,
                    width: mainFrame.width,
                    height: mainFrame.height
                )
                let target = WindowLayoutStore.clampRect(sizedRect, toAvailableScreens: availableScreens)
                window.setFrame(target, display: true)
            }

            let saveHandler: @Sendable (Notification) -> Void = { [weak self] _ in
                Task { @MainActor in
                    guard let self, let win = self.attachedWindow else { return }
                    let screenName = win.screen?.localizedName
                    self.layoutStore.save(
                        SavedWindowFrame(rect: win.frame, screenName: screenName),
                        for: self.windowID
                    )
                }
            }

            observers.append(
                NotificationCenter.default.addObserver(
                    forName: NSWindow.didResizeNotification,
                    object: window,
                    queue: .main,
                    using: saveHandler
                )
            )
            observers.append(
                NotificationCenter.default.addObserver(
                    forName: NSWindow.didMoveNotification,
                    object: window,
                    queue: .main,
                    using: saveHandler
                )
            )
        }
    }
}
