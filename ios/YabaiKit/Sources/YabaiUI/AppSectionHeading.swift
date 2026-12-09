import SwiftUI

public struct AppSectionHeading: View {
    @Environment(\.appTheme) private var theme
    let text: String
    let count: String?
    public init(_ text: String, count: String? = nil) { self.text = text; self.count = count }
    public var body: some View {
        HStack(spacing: AppLayout.headingGap) {
            Text(text).appTextStyle(AppTypography.sectionHeading).foregroundStyle(theme.colors[.labelAccent].color)
            if let count {
                Text(count).appTextStyle(AppTypography.sectionCount).monospacedDigit().foregroundStyle(theme.colors[.onSurfaceVariant].color)
            }
        }.lineLimit(1).accessibilityElement(children: .combine).accessibilityAddTraits(.isHeader)
    }
}
#Preview { KitPreview { AppSectionHeading("All books", count: "1,474"); AppSectionHeading("Your lists") } }
