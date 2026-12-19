import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopLibraryControlTests {
    @Test func activeQueueWinsAndPreservesAccessibleProgress() {
        let active = LoopDownloadsButton(activeCount: 2, progress: 0.33, hasFailed: true) {}
        #expect(active.busy && !active.failed)
        #expect(active.label == "Downloads, 2 downloading")
        #expect(active.value == Float(0.33).formatted(.percent.precision(.fractionLength(0))))
        let waiting = LoopDownloadsButton(activeCount: 1, progress: nil, hasFailed: false) {}
        #expect(waiting.value == "In progress")
        let failed = LoopDownloadsButton(activeCount: 0, progress: 0, hasFailed: true) {}
        #expect(failed.failed && !failed.busy)
        #expect(failed.label == "Downloads, a download failed")
        #expect(failed.value.isEmpty)
        let idle = LoopDownloadsButton(activeCount: 0, progress: nil, hasFailed: false) {}
        #expect(!idle.failed && !idle.busy)
        #expect(idle.label == "Downloads")
    }

    @Test func marksStaySeparateFromSelectionAndPreserveSecondaryStatus() {
        let score = LoopCoverMark.rating("4.5", description: "Rated 4.5")
        let review = LoopJacketMarks(comic: false, downloaded: false, finished: false,
                                     rating: score, selection: nil)
        #expect(review.leading == score && !review.reserveBottom)
        let complete = LoopJacketMarks(comic: false, downloaded: false, finished: true,
                                       rating: score, selection: nil)
        #expect(complete.leading == score && !complete.reserveBottom)
        for selection in [true, false] {
            let selecting = LoopJacketMarks(comic: false, downloaded: false, finished: false,
                                            rating: score, selection: selection)
            #expect(selecting.reserveTop && selecting.leading == nil)
            #expect(selecting.lower == score)
            let both = LoopJacketMarks(comic: true, downloaded: true, finished: true,
                                       rating: nil, selection: selection)
            #expect(both.leading == .downloaded && both.lower == .finished)
            let rated = LoopJacketMarks(comic: false, downloaded: true, finished: true,
                                        rating: score, selection: selection)
            #expect(rated.leading == .downloaded && rated.lower == score)
            #expect(rated.lower?.label == "Rated 4.5")
        }
    }

    @Test func jacketOverlaysDoNotAffectMeasurement() throws {
        for theme in [DesignTokens.graphite, DesignTokens.paper] {
            for width in [60, 80, 111] {
                let content = Color.gray.frame(width: CGFloat(width), height: CGFloat(width) * 1.5)
                    .modifier(LoopJacketMarks(comic: false, downloaded: true, finished: true,
                                              rating: .rating("4.5", description: "Rated 4.5"), selection: true))
                    .appTheme(theme)
                let image = try #require(ImageRenderer(content: content).cgImage)
                #expect(image.width == width && image.height == width * 3 / 2 + width % 2)
            }
        }
    }
}
