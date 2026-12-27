import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopLibraryControlTests {
    @Test func activeQueueWinsAndPreservesAccessibleProgress() {
        let active = LoopDownloadsButton(activeCount: 2, progress: 0.33, hasFailed: true) {}
        #expect(active.busy && !active.failed)
        #expect(active.label == "Downloads, 2 downloading")
        #expect(active.value == Float(0.33).formatted(.percent.precision(.fractionLength(0))) + ", a download failed")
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

    @Test func oneLeadingMarkUsesTheRenderedPriority() {
        let score = LoopCoverMark.rating("4", description: "Rated 4")
        func mark(_ issues: String?, downloaded: Bool, finished: Bool, selected: Bool? = nil) -> LoopCoverMark? {
            LoopJacketMarks(comic: true, downloaded: downloaded, finished: finished,
                             rating: score, selection: selected, seriesCount: issues).leading
        }
        #expect(mark("3 issues", downloaded: true, finished: true) == .series("3 issues"))
        #expect(mark("1 volume", downloaded: false, finished: false) == .series("1 volume"))
        #expect(mark(nil, downloaded: true, finished: true) == .downloaded)
        #expect(mark(nil, downloaded: false, finished: true) == score)
        #expect(mark(nil, downloaded: false, finished: false) == nil)
        #expect(LoopJacketMarks(comic: false, downloaded: false, finished: true,
                               rating: nil, selection: nil).leading == nil)
        for selection in [true, false] {
            #expect(mark("3 issues", downloaded: true, finished: true, selected: selection) == nil)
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
