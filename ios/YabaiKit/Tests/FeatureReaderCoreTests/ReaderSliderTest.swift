import SwiftUI
import Testing
@testable import FeatureReaderCore

struct ReaderSliderTest {
    @Test func pageOneStartsAtZeroButCountsTowardThePercentage() {
        #expect(readerPagePosition(0, 4) == 0)
        #expect(readerPagePercent(0, 4) == 0.25)
        #expect(readerPagePosition(1, 4) == 1 / Float(3))
        #expect(readerPagePercent(1, 4) == 0.5)
        #expect(readerPagePosition(3, 4) == 1)
        #expect(readerPagePercent(3, 4) == 1)
    }

    @Test func seekingToTheKnobReturnsTheSamePageInEitherDirection() {
        for count in [1, 2, 10, 513] {
            for index in 0..<count {
                let position = readerPagePosition(index, count)
                #expect(readerSeekPage(position, count) == index)
                let mirrored = orientReaderProgress(progress: position, readingDirection: .rtl)
                #expect(readerSeekPage(resolveReaderProgressSelection(horizontalFraction: mirrored, readingDirection: .rtl), count) == index)
            }
        }
    }

    @Test func outOfBoundsSeeksClampAndTiesRoundUp() {
        #expect(readerSeekPage(-1, 4) == 0)
        #expect(readerSeekPage(0.5, 4) == 2)
        #expect(readerSeekPage(1.2, 4) == 3)
        #expect(readerPagePosition(-1, 4) == 0)
        #expect(readerPagePosition(4, 4) == 1)
        #expect(readerPagePercent(-1, 4) == 0.25)
        #expect(readerPagePercent(9, 4) == 1)
    }

    @Test func emptyAndSinglePageBooksHaveNoSeekDistance() {
        for count in [-1, 0, 1] {
            #expect(readerPagePosition(0, count) == 0)
            #expect(readerSeekPage(1, count) == 0)
        }
        #expect(readerPagePercent(0, 0) == 0)
        #expect(readerPagePercent(0, 1) == 1)
    }

    @MainActor @Test func voiceOverUsesThePageAndKeepsProgressAsCustomContent() {
        let seek = ReaderDockSeek(position: 1 / 3, percent: "50%", label: "2 / 4", reversed: true,
                                  accessibilityValue: "Page 2 of 4", onPreview: { _ in }, onSeek: { _ in }, onStep: { _ in })
        var tree = ""
        dump(seek.body, to: &tree, maxDepth: 20, maxItems: 500)
        for label in ["Reading position", "reader-page-slider", "Page 2 of 4", "Progress", "50%"] {
            #expect(tree.contains(label))
        }
    }
}
