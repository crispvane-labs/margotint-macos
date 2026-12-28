import Foundation
import CoreGraphics

/// Durable local storage for persistent window size & multi-monitor position
/// across app restarts and macOS reboots.
public struct SavedWindowFrame: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var screenName: String?

    public init(rect: CGRect, screenName: String? = nil) {
        self.x = Double(rect.origin.x)
        self.y = Double(rect.origin.y)
        self.width = max(320, Double(rect.size.width))
        self.height = max(240, Double(rect.size.height))
        self.screenName = screenName
    }

    public var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

public final class WindowLayoutStore: @unchecked Sendable {
    private static let keyPrefix = "margotint_window_frame_v1_"
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func save(_ frame: SavedWindowFrame, for windowID: String) {
        if let data = try? JSONEncoder().encode(frame) {
            defaults.set(data, forKey: Self.keyPrefix + windowID)
        }
    }

    public func load(for windowID: String) -> SavedWindowFrame? {
        guard let data = defaults.data(forKey: Self.keyPrefix + windowID),
              let frame = try? JSONDecoder().decode(SavedWindowFrame.self, from: data) else {
            return nil
        }
        return frame
    }

    /// Resolve a saved frame onto currently connected displays without discarding
    /// the persisted layout when an external monitor is temporarily disconnected.
    public static func clampRect(_ rect: CGRect, toAvailableScreens screens: [CGRect]) -> CGRect {
        guard !screens.isEmpty else { return rect }
        // If frame already intersects any connected screen with meaningful area, keep it as-is.
        for screen in screens {
            let intersection = rect.intersection(screen)
            if !intersection.isNull && intersection.width >= 120 && intersection.height >= 80 {
                return rect
            }
        }
        // Fallback onto primary active display safely.
        let primary = screens[0]
        let clampedW = min(rect.width, primary.width)
        let clampedH = min(rect.height, primary.height)
        let clampedX = min(max(rect.origin.x, primary.minX), primary.maxX - clampedW)
        let clampedY = min(max(rect.origin.y, primary.minY), primary.maxY - clampedH)
        return CGRect(x: clampedX, y: clampedY, width: clampedW, height: clampedH)
    }
}
