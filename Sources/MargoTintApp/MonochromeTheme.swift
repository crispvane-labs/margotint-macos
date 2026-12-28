import SwiftUI
import AppKit

/// Pure high-contrast monochrome palette (#FFFFFF / #000000) across Light and Dark modes.
struct MonochromePalette {
    let isDark: Bool

    var background: Color { isDark ? .black : .white }
    var foreground: Color { isDark ? .white : .black }

    // Default (unselected) button: Light = black bg/white text; Dark = white bg/black text
    var buttonBg: Color { isDark ? .white : .black }
    var buttonFg: Color { isDark ? .black : .white }

    // Selected / active button: Light = white bg/black text/black outline; Dark = black bg/white text/white outline
    var activeButtonBg: Color { isDark ? .black : .white }
    var activeButtonFg: Color { isDark ? .white : .black }
    var activeButtonBorder: Color { isDark ? .white : .black }
}

/// Reusable monochrome button with 4 rounded corners and dynamic "✓ " prefix when active or clicked.
struct MonochromeButton: View {
    let title: String
    let isActive: Bool
    let fullWidth: Bool
    let action: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @State private var flashActive = false

    init(
        _ title: String,
        isActive: Bool = false,
        fullWidth: Bool = false,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.isActive = isActive
        self.fullWidth = fullWidth
        self.action = action
    }

    private var effectiveActive: Bool { isActive || flashActive }

    private var displayTitle: String {
        let stripped = title.hasPrefix("✓ ") ? String(title.dropFirst(2)) : title
        return effectiveActive ? "✓ \(stripped)" : stripped
    }

    var body: some View {
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        Button {
            if !isActive {
                flashActive = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                    flashActive = false
                }
            }
            action()
        } label: {
            Text(displayTitle)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(effectiveActive ? palette.activeButtonFg : palette.buttonFg)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .frame(maxWidth: fullWidth ? .infinity : nil)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(effectiveActive ? palette.activeButtonBg : palette.buttonBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            effectiveActive ? palette.activeButtonBorder : palette.buttonBg,
                            lineWidth: 2
                        )
                )
        }
        .buttonStyle(.plain)
    }
}
