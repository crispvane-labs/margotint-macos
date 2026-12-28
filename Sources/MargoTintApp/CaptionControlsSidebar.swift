import SwiftUI
import MargoTintCore

struct CaptionControlsSidebar: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    @State private var fontSizeDraft: String = ""
    @State private var fontSizeDirty: Bool = false
    @State private var fontClampNote: String = ""

    private static let captionColors: [(label: String, hex: String)] = [
        ("White", "#FFFFFF"),
        ("Yellow", "#FFFF00"),
        ("Green", "#00FF00"),
        ("Cyan", "#00FFFF"),
        ("Blue", "#0000FF"),
        ("Magenta", "#FF00FF"),
        ("Red", "#FF0000"),
        ("Black", "#000000")
    ]

    private static let outlinePresets: [(label: String, hex: String?)] = [
        ("None", nil),
        ("Black", "#000000"),
        ("White", "#FFFFFF"),
        ("Yellow", "#FFD600"),
        ("Cyan", "#00E5FF"),
        ("Vermilion", "#FF3D00"),
        ("Green", "#00E676")
    ]

    var body: some View {
        @Bindable var bindable = appState
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                // CATEGORY 1: BACKGROUND & BOX (Alphabetical)
                cardSection("Background & Box", palette: palette) {
                    optionPickerRow(
                        label: "Background Colour",
                        selection: $bindable.settings.backgroundColor,
                        options: Self.captionColors.map { ($0.hex, $0.label) },
                        palette: palette
                    )

                    optionPickerRow(
                        label: "Background Opacity",
                        selection: $bindable.settings.backgroundOpacityPct,
                        options: MargoTintSettings.allowedBackgroundOpacities.map { ($0, "\($0)%") },
                        palette: palette
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Resizable Caption Box")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.foreground)
                            Spacer()
                            MonochromeButton(
                                appState.settings.roundedBackgroundEnabled ? "On" : "Off",
                                isActive: appState.settings.roundedBackgroundEnabled
                            ) {
                                let nextOn = !appState.settings.roundedBackgroundEnabled
                                appState.settings.roundedBackgroundEnabled = nextOn
                                if !nextOn {
                                    appState.settings.maxFontSizeToBox = false
                                    appState.settings.backgroundOpacityPct = 0
                                } else if appState.settings.backgroundOpacityPct == 0 {
                                    appState.settings.backgroundOpacityPct = 75
                                }
                            }
                            MonochromeButton("Reset Box") {
                                appState.settings.captionBox = .default
                            }
                        }

                        MonochromeButton(
                            "Max Font Size",
                            isActive: appState.settings.roundedBackgroundEnabled && appState.settings.maxFontSizeToBox,
                            fullWidth: true
                        ) {
                            let nextMax = !(appState.settings.roundedBackgroundEnabled && appState.settings.maxFontSizeToBox)
                            appState.settings.roundedBackgroundEnabled = true
                            appState.settings.maxFontSizeToBox = nextMax
                            if nextMax && appState.settings.backgroundOpacityPct == 0 {
                                appState.settings.backgroundOpacityPct = 75
                            }
                        }

                        Text("Drag borders to resize or corners (hand cursor) to reposition inside the video frame.")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.foreground)
                    }

                    optionPickerRow(
                        label: "Window Colour",
                        selection: $bindable.settings.windowColor,
                        options: Self.captionColors.map { ($0.hex, $0.label) },
                        palette: palette
                    )

                    optionPickerRow(
                        label: "Window Opacity",
                        selection: $bindable.settings.windowOpacityPct,
                        options: MargoTintSettings.allowedBackgroundOpacities.map { ($0, "\($0)%") },
                        palette: palette
                    )
                }

                // CATEGORY 2: FONT & SIZE (Alphabetical)
                cardSection("Font & Size", palette: palette) {
                    optionPickerRow(
                        label: "Font Colour",
                        selection: $bindable.settings.fontColor,
                        options: Self.captionColors.map { ($0.hex, $0.label) },
                        palette: palette
                    )

                    optionPickerRow(
                        label: "Font Family",
                        selection: $bindable.settings.fontFamily,
                        options: CaptionFontFamily.sortedAll.map { ($0, $0.displayTitle) },
                        palette: palette
                    )

                    optionPickerRow(
                        label: "Font Opacity",
                        selection: $bindable.settings.fontOpacityPct,
                        options: MargoTintSettings.allowedFontOpacities.map { ($0, "\($0)%") },
                        palette: palette
                    )

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Font Size")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.foreground)
                            Spacer()
                            Text(fontSizeBadgeText)
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(palette.foreground)
                        }

                        TextField("Enter px", text: $fontSizeDraft)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundStyle(palette.foreground)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(palette.background)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(palette.foreground, lineWidth: 2)
                            )
                            .onChange(of: fontSizeDraft) { _, newVal in
                                let digits = String(newVal.filter(\.isNumber).prefix(3))
                                if digits != newVal {
                                    fontSizeDraft = digits
                                }
                                fontSizeDirty = true
                            }
                            .onSubmit {
                                commitFontSize()
                            }

                        Text(fontClampNote.isEmpty ? "Range: 14 px (min) – \(appState.liveMaxFontSizePx) px (current video max)." : fontClampNote)
                            .font(.system(size: 11))
                            .foregroundStyle(palette.foreground)
                    }
                }

                // CATEGORY 3: OUTLINE & EDGE (Alphabetical)
                cardSection("Outline & Edge", palette: palette) {
                    optionPickerRow(
                        label: "Character Edge Style",
                        selection: $bindable.settings.characterEdgeStyle,
                        options: CharacterEdgeStyle.allCases.map { ($0, $0.displayTitle) },
                        palette: palette
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Outline Colour")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.foreground)
                            Spacer()
                            Text(outlineActive ? appState.settings.outlineColor : "None")
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(palette.foreground)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                            ForEach(Self.outlinePresets, id: \.label) { preset in
                                let selected: Bool = {
                                    if preset.hex == nil { return !outlineActive }
                                    return outlineActive && appState.settings.outlineColor == preset.hex
                                }()
                                MonochromeButton(preset.label, isActive: selected, fullWidth: true) {
                                    if let hex = preset.hex {
                                        appState.settings.outlineEnabled = true
                                        appState.settings.outlineColor = hex
                                        if appState.settings.outlineThicknessPx <= 0 {
                                            appState.settings.outlineThicknessPx = 1.5
                                        }
                                    } else {
                                        appState.settings.outlineEnabled = false
                                    }
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Outline Thickness")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(palette.foreground)
                            Spacer()
                            Text(outlineActive ? String(format: "%.1f px", appState.settings.outlineThicknessPx) : "Off")
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(palette.foreground)
                        }

                        HStack(spacing: 8) {
                            MonochromeButton("−") {
                                let cur = outlineActive ? appState.settings.outlineThicknessPx : 0
                                let next = max(0, cur - 0.5)
                                appState.settings.outlineThicknessPx = next
                                appState.settings.outlineEnabled = next > 0
                            }
                            Slider(
                                value: Binding(
                                    get: { outlineActive ? appState.settings.outlineThicknessPx : 0 },
                                    set: { val in
                                        let snapped = (val / 0.5).rounded() * 0.5
                                        appState.settings.outlineThicknessPx = snapped
                                        appState.settings.outlineEnabled = snapped > 0
                                    }
                                ),
                                in: 0...18,
                                step: 0.5
                            )
                            MonochromeButton("+") {
                                let cur = outlineActive ? appState.settings.outlineThicknessPx : 0
                                let next = min(18, cur + 0.5)
                                appState.settings.outlineThicknessPx = next
                                appState.settings.outlineEnabled = next > 0
                            }
                        }
                    }
                }
            }
            .padding(14)
        }
        .frame(width: 340)
        .background(palette.background)
        .onAppear { syncDraftFromSettings() }
        .onChange(of: appState.settings.fontSizePx) { _, _ in
            if !fontSizeDirty { syncDraftFromSettings() }
        }
    }

    private var outlineActive: Bool {
        appState.settings.outlineEnabled && appState.settings.outlineThicknessPx > 0
    }

    private var fontSizeBadgeText: String {
        if appState.settings.roundedBackgroundEnabled && appState.settings.maxFontSizeToBox {
            return "Max (Box)"
        }
        if let px = appState.settings.fontSizePx {
            return "\(px) px"
        }
        return "Default"
    }

    private func syncDraftFromSettings() {
        if let px = appState.settings.fontSizePx, !appState.settings.maxFontSizeToBox {
            fontSizeDraft = String(px)
        } else {
            fontSizeDraft = ""
        }
        fontSizeDirty = false
    }

    private func commitFontSize() {
        guard fontSizeDirty else { return }
        fontSizeDirty = false
        let digits = fontSizeDraft.filter(\.isNumber)
        if digits.isEmpty {
            fontClampNote = ""
            appState.settings.fontSizePx = nil
            appState.settings.maxFontSizeToBox = false
            return
        }
        guard let entered = Int(digits) else { return }
        appState.webController.clampFontSize(entered) { fitted, clamped in
            fontSizeDraft = String(fitted)
            fontClampNote = clamped
                ? "Auto-adjusted to \(fitted) px (max font size that fits inside the box)."
                : ""
            appState.settings.fontSizePx = fitted
            appState.settings.maxFontSizeToBox = false
        }
    }

    @ViewBuilder
    private func cardSection<Content: View>(
        _ title: String,
        palette: MonochromePalette,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(palette.foreground)
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.background)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(palette.foreground, lineWidth: 2)
        )
    }

    @ViewBuilder
    private func optionPickerRow<T: Hashable>(
        label: String,
        selection: Binding<T>,
        options: [(T, String)],
        palette: MonochromePalette
    ) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(palette.foreground)
            Spacer()
            Picker(label, selection: selection) {
                ForEach(options, id: \.0) { value, title in
                    Text(title).tag(value)
                }
            }
            .labelsHidden()
            .frame(maxWidth: 165)
        }
    }
}
