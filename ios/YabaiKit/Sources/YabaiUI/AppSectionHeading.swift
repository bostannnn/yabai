import SwiftUI

public struct AppSectionHeading: View {
    @Environment(\.appTheme) private var theme
    let text: String
    let count: String?
    let countBelow: Bool

    public init(_ text: String, count: String? = nil, countBelow: Bool = false) {
        self.text = text
        self.count = count
        self.countBelow = countBelow
    }

    public var body: some View {
        Group {
            if countBelow {
                VStack(alignment: .leading, spacing: 0) { labels }
            } else {
                HStack(spacing: AppLayout.headingGap) { labels }
            }
        }.lineLimit(1).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder private var labels: some View {
        Text(text).appTextStyle(AppTypography.sectionHeading).foregroundStyle(theme.colors[.labelAccent].color)
        if let count {
            Text(count).appTextStyle(AppTypography.sectionCount).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color)
        }
    }
}
#Preview { KitPreview { AppSectionHeading("All books", count: "1,474"); AppSectionHeading("Your lists") } }
