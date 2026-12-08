import SwiftUI

/// A title that IS the content; never the name of a top-level screen (project/titles.md).
public struct AppScreenTitle: View {
    @Environment(\.appTheme) private var theme
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).appTextStyle(AppTypography.displayTitle).foregroundStyle(theme.colors[.onSurface].color)
            .lineLimit(2).accessibilityAddTraits(.isHeader)
    }
}
#Preview { KitPreview { AppScreenTitle("The Lantern Keepers") } }
