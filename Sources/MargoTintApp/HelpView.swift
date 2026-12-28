import SwiftUI
import MargoTintCore

struct HelpView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.colorScheme) private var colorScheme

    private var filteredTopics: [HelpTopic] {
        let matcher = BooleanSearchParser.compile(appState.helpSearchQuery)
        return HelpTopic.sortedAll.filter { topic in
            matcher("\(topic.rawValue) \(topic.bodyText)")
        }
    }

    var body: some View {
        @Bindable var bindableState = appState
        let palette = MonochromePalette(isDark: colorScheme == .dark)

        VStack(alignment: .leading, spacing: 14) {
            Text("Help")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(palette.foreground)

            // Search Help fixed at top (core Boolean & standard search operators)
            TextField("Search Help (AND, OR, NOT, \"phrase\", *)", text: $bindableState.helpSearchQuery)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(palette.foreground)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(palette.background)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.foreground, lineWidth: 2)
                )

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if filteredTopics.isEmpty {
                        Text("No Help topics match your search query.")
                            .font(.system(size: 13))
                            .foregroundStyle(palette.foreground)
                    } else {
                        ForEach(filteredTopics) { topic in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(topic.rawValue)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(palette.foreground)
                                Text(topic.bodyText)
                                    .font(.system(size: 13))
                                    .foregroundStyle(palette.foreground)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(
                                        palette.foreground,
                                        lineWidth: appState.selectedHelpTopic == topic ? 3 : 1.5
                                    )
                            )
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.background)
        .background(
            WindowPersistenceAccessor(
                windowID: "help",
                matchMainOnFirstOpen: false,
                layoutStore: appState.windowLayoutStore
            )
        )
    }
}

struct AboutView: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = MonochromePalette(isDark: colorScheme == .dark)
        VStack(alignment: .leading, spacing: 12) {
            Text("About MargoTint")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(palette.foreground)
            Text("Version 0.1.0 (macOS)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.foreground)
            Text("Zero-PII local-first macOS YouTube caption customizer with high-contrast monochrome accessibility.")
                .font(.system(size: 13))
                .foregroundStyle(palette.foreground)
            Text("Independent app — not affiliated with YouTube or Google LLC.")
                .font(.system(size: 12))
                .foregroundStyle(palette.foreground)
            Spacer()
        }
        .padding(20)
        .frame(width: 380, height: 220, alignment: .topLeading)
        .background(palette.background)
    }
}
