import SwiftUI
import Testing
@testable import YabaiUI

@MainActor struct LoopLibraryControlTests {
    @Test func shelfTabsFitBesideSeeAll() throws {
        let link = Text("See all").loopText(LoopReadingLayout.shelfTab).frame(minWidth: 44)
        let linkWidth = try #require(ImageRenderer(content: link).cgImage).width
        let reserved = 2 * AppLayout.gutter + AppLayout.controlInset + CGFloat(linkWidth)
        for width: CGFloat in [320, 375, 390, 402, 440] {
            let available = width - reserved
            var sizes: [CGSize] = []
            for selection in 0..<3 {
                let group = LoopShelfSegments {
                    LoopShelfSegment("In progress", count: "16", selected: selection == 0) {}
                    LoopShelfSegment("Up next", count: "21", selected: selection == 1) {}
                    LoopShelfSegment("Finished", count: "154", selected: selection == 2) {}
                }
                let renderer = ImageRenderer(content: group.dynamicTypeSize(.large))
                renderer.proposedSize = ProposedViewSize(width: available, height: nil)
                let image = try #require(renderer.cgImage)
                #expect(CGFloat(image.width) <= available)
                // Narrow phones may place counts below labels, but keep a single row of buttons.
                #expect((44...56).contains(image.height))
                sizes.append(CGSize(width: image.width, height: image.height))
            }
            #expect(sizes.allSatisfy { $0 == sizes.first })
        }
    }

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
        func mark(_ issues: Int?, downloaded: Bool, finished: Bool, selected: Bool? = nil) -> LoopCoverMark? {
            LoopJacketMarks(comic: true, downloaded: downloaded, finished: finished,
                             rating: score, selection: selected, issueCount: issues).leading
        }
        #expect(mark(3, downloaded: true, finished: true) == .issues(3))
        #expect(mark(nil, downloaded: true, finished: true) == .downloaded)
        #expect(mark(nil, downloaded: false, finished: true) == score)
        #expect(mark(nil, downloaded: false, finished: false) == nil)
        #expect(LoopJacketMarks(comic: false, downloaded: false, finished: true,
                               rating: nil, selection: nil).leading == nil)
        for selection in [true, false] {
            #expect(mark(3, downloaded: true, finished: true, selected: selection) == nil)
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
