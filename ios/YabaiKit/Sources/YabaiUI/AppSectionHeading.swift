import SwiftUI

public struct AppSectionHeading: View {
    @Environment(\.loopColors) private var loop
    @Environment(\.appTheme) private var theme
    let text: String
    let count: String?
    let countBelow: Bool
    let titleStyle: AppTextStyle

    public init(_ text: String, count: String? = nil, countBelow: Bool = false,
                titleStyle: AppTextStyle = AppTypography.sectionHeading) {
        self.text = text
        self.count = count
        self.countBelow = countBelow
        self.titleStyle = titleStyle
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
        Text(text).appTextStyle(titleStyle).foregroundStyle(theme.colors[.labelAccent].color)
        if let count {
            Text(count).appTextStyle(AppTypography.sectionCount).monospacedDigit().foregroundStyle(loop.muted)
        }
    }
}
#Preview { KitPreview { AppSectionHeading("All books", count: "1,474"); AppSectionHeading("Your lists") } }
