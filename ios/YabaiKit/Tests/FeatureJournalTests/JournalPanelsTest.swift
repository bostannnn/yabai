import SwiftUI
import YabaiUI
import Testing
@testable import FeatureJournal

struct JournalPanelsTest {
    @Test func ratingsUseActionAndHighlightInHighContrast() {
        var environment = EnvironmentValues()
        environment.appTheme = DesignTokens.highContrast
        let colors = environment.loopColors
        #expect(colors.highContrast)
        for half in 1...10 { #expect(colors.ratingBlock(half, rating: 10) == colors.action) }
        #expect(colors.ratingBar(best: true) == colors.highlight)
        #expect(colors.ratingBar(best: false) == colors.action)
        environment.appTheme = DesignTokens.paper
        let regular = environment.loopColors
        #expect(regular.ratingBlock(6, rating: 9) == LoopLight.Panel.ratingBar)
        #expect(regular.ratingBlock(7, rating: 9) == regular.action)
        #expect(regular.ratingBar(best: true) == regular.action)
        #expect(regular.ratingBar(best: false) == LoopLight.Panel.ratingBar)
    }

    @Test func curveStandsOverLabelsAndStopsAtToday() {
        let points = journalCurvePoints([0, 50, 100, 0, 0], last: 2, width: 100, top: 10, bottom: 110)
        #expect(points.map(\.x) == [10, 30, 50])
        #expect(points.map(\.y) == [110, 60, 10])
    }

    @Test func emptyCurveLiesOnGround() {
        let points = journalCurvePoints([0, 0, 0], last: 5, width: 90, top: 0, bottom: 40)
        #expect(points.count == 3)
        #expect(points.allSatisfy { $0.y == 40 })
        #expect(journalCurvePoints([], last: 3, width: 90, top: 0, bottom: 40).isEmpty)
    }

    @MainActor @Test func phoneRowCapsThirteenTitlesAtTwelveFullWidthTiles() throws {
        let overview = jOverview(finished: (1...13).map { jSummary("Book \($0)") })
        let titles = overview.browserTitles(reading: overview.whatYouRead(timeZone: journalTestZone), waitingOnly: false)
        try #require(titles.count == 13)
        for count in [1, 12, 13] {
            let row = JournalCoverRow(items: Array(titles.prefix(count)), timeZone: journalTestZone,
                                      longest: nil, open: { _ in })
            let image = try #require(ImageRenderer(content: row.fixedSize().appTheme(DesignTokens.graphite)).cgImage)
            let tiles = min(12, count)
            #expect(image.width == tiles * 116 + (tiles - 1) * Int(AppLayout.gridGap))
        }
    }
}
