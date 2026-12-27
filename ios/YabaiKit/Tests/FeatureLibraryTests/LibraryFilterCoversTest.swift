import CoreModel
import SwiftUI
import Testing
import YabaiUI
@testable import FeatureLibrary

struct LibraryFilterCoversTest {
    private func book(_ id: String, genres: [String] = [], tags: [String] = [], series: String? = nil) -> ReadableItem {
        .init(id: id, sourceType: .GRIMMORY, libraryId: "1", title: id, format: .EPUB,
              bookMetadata: .init(seriesName: series, genres: genres, tags: tags))
    }

    @Test("a genre shows three of its books, those that say most about it first")
    func genre() {
        let index = LibraryCoverIndex.of([
            book("mixed", genres: ["Fantasy", "Humour", "War"]), book("a", genres: ["Fantasy"]),
            book("b", genres: ["Fantasy"]), book("c", genres: ["fantasy", "Humour"])
        ])
        #expect(index.books(.Genre, "FANTASY").map(\.id) == ["a", "b", "c"])
        #expect(index.books(.Genre, "Humour").map(\.id) == ["c", "mixed"])
        #expect(index.books(.Genre, "Poetry").isEmpty)
    }

    @Test("places and periods find the books whose tags name them")
    func placesAndPeriods() {
        let index = LibraryCoverIndex.of([book("a", tags: ["Japan", "1940s"]), book("b", tags: ["Japan"])])
        #expect(index.books(.SetIn, "Japan").map(\.id) == ["a", "b"])
        #expect(index.books(.When, "1940s").map(\.id) == ["a"])
    }

    @Test("a series keeps all its books, in order, so it can say how many are read")
    func series() {
        let series = (1...5).reversed().map { book("issue \($0)", series: "Star Courier") }
        let index = LibraryCoverIndex.of(series)
        #expect(index.books(.Series, "Star Courier").map(\.id) == (1...5).map { "issue \($0)" })
    }

    @MainActor @Test func howManyAreReadIsOnlySaidWhileAllOfTheSeriesIsInView() async {
        let series = (1...3).map { book("issue \($0)", series: "Star Courier") }
        let covers = LibraryFilterCovers(pool: series, progress: {
            ["issue 1": .init(label: "Read", fraction: 1, isFinished: true)]
        }, coverImageUrlProvider: { _, _ in nil }, onCoverVisible: { _, _ in })
        await covers.prepare()
        #expect(covers.readCount("Star Courier", shown: 3) == 1)
        #expect(covers.readCount("Star Courier", shown: 1) == 0)
        #expect(covers.readCount("Star Courier", shown: nil) == 0)
    }

    @MainActor @Test func picksReuseTheIndexButShowingAndReadCountsStayLive() async throws {
        let pool = [book("a", series: "Star"), book("b", series: "Star")]
        var input = LibraryScreenInput(source: .GRIMMORY, browseContextKey: "test", items: pool)
        input.filterPool = pool
        let screen = LibraryScreenState(input: input)
        let covers = try #require(screen.filterCovers)
        #expect(covers.books(.Series, "Star").isEmpty)
        await covers.prepare()
        #expect(covers.readCount("Star", shown: 2) == 0)
        input.items = [pool[1]]
        input.filters = .init(authors: ["A"])
        input.actionContext.progressByItemId["b"] = .init(label: "Finished", fraction: 1, isFinished: true)
        screen.update(input)
        #expect(screen.filterCovers === covers)
        #expect(covers.readCount("Star", shown: 2) == 1)
        #expect(covers.showing().map(\.id) == ["b"])
        input.filterPool = [pool[0]]
        screen.update(input)
        #expect(screen.filterCovers !== covers)
    }
}
