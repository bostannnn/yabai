import CoreModel
import Foundation
import Testing
@testable import FeatureLibrary

@MainActor struct FilterInteractionTimingTests {
    @Test func interactions() async throws {
        let authors = (0..<5000).map { "Author \($0) " + String(UnicodeScalar(65 + $0 % 26)!) + "name" }
        let books = (0..<10000).map { i in
            ReadableItem(id: String(i), sourceType: .GRIMMORY, libraryId: "1", title: "Volume \(i)",
                         format: .EPUB, bookMetadata: .init(authors: [authors[i % authors.count]], tags: ["Tag \(i % 100)"]))
        }
        let facets = LibraryFilterFacets(authors: authors, counts: .init(authors: ModelStringMap(authors.map { (rootLower($0), 2) })))
        func context() -> LibraryTagSortingContext {
            .init(sortingBySource: [:], items: books, onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil)
        }
        // A main-actor task stays on the main thread. Thread CPU omits the wait for the worker.
        func timed<T>(_ name: String, _ work: @MainActor () async -> T) async -> T {
            let start = DispatchTime.now()
            let cpu = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            let result = await work()
            let elapsed = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - cpu
            print("FILTER-MS", name, Double(elapsed) / 1e6,
                  "wall", Double(DispatchTime.now().uptimeNanoseconds - start.uptimeNanoseconds) / 1e6)
            return result
        }
        for _ in 0..<3 {
            let state = LibraryFilterSheetState(panels: AllLibraryFilterPanels, facets: facets, shownCount: books.count, source: .GRIMMORY)
            func page() async -> LibraryFacetRows? {
                await state.prepareFacets()
                guard let data = state.prepared?.rows else { return nil }
                return LibraryFacetList(state: state, covers: nil, panel: .Author, data: data,
                                        searching: !state.saved.facetQuery.isEmpty).data
            }
            await timed("tags") { await state.updateTagContext(context()) }
            let list = await timed("open") { state.push(.Author); return await page() }
            let target = try #require(list?.rows.last?.id)
            let active = await timed("scroll") { list?.groupByID[target] }
            #expect(active == "Z")
            let matches = await timed("section") { state.setFacetQuery("a"); return await page() }
            #expect((matches?.rows.count ?? 0) > 5000)
            state.back()
            let found = await timed("find") { state.setFindQuery("a"); await state.prepareFacets(); return state.prepared?.found }
            #expect(found?.first?.matches.count == 8)
            state.setFindQuery("")
            state.push(.Author)
            let picked = await timed("pick") {
                state.toggle(.Author, value: authors[0])
                await state.updateTagContext(context())
                state.update(panels: AllLibraryFilterPanels, filters: state.filters, facets: facets, libraryTitlesById: [:], shownCount: 2, totalCount: nil)
                return await page()
            }
            #expect(picked?.rows.first(where: { $0.value != nil })?.value?.selected == true)
        }
    }
}
