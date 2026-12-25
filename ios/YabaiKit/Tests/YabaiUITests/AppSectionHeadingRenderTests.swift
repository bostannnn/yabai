import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct AppSectionHeadingRenderTests {
    private let theme = DesignTokens.paper

    @ViewBuilder private var labels: some View {
        Text("All books").appTextStyle(AppTypography.sectionHeading).foregroundStyle(theme.colors[.labelAccent].color)
        Text("1,234 of 2,190").appTextStyle(AppTypography.sectionCount).monospacedDigit()
            .foregroundStyle(LoopColors.palettes[.paper]?.muted ?? .clear)
    }

    @Test func defaultMatchesLoopInlineHeading() throws {
        try compare(AppSectionHeading("All books", count: "1,234 of 2,190"),
                    with: HStack(spacing: AppLayout.headingGap) { labels }.lineLimit(1))
    }

    @Test func stackedCountStartsAtLeadingEdge() throws {
        try compare(AppSectionHeading("All books", count: "1,234 of 2,190", countBelow: true),
                    with: VStack(alignment: .leading, spacing: 0) { labels }.lineLimit(1))
    }

    private func compare(_ heading: AppSectionHeading, with reference: some View) throws {
        let actual = try #require(ImageRenderer(content: heading.appTheme(theme)).cgImage)
        let expected = try #require(ImageRenderer(content: reference.appTheme(theme)).cgImage)
        #expect(actual.width == expected.width && actual.height == expected.height)
        let pixels = try #require(actual.dataProvider?.data) as Data
        let baseline = try #require(expected.dataProvider?.data) as Data
        #expect(pixels == baseline)
    }
}
