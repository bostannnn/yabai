import CoreModel
import SwiftUI
import Synchronization
import Testing
import YabaiUI
@testable import FeatureLibrary

@MainActor struct LibraryScreens2Round2Tests {
    @Test(arguments: ["commit", "slider", "unknown"])
    func exactPagesPreservesLaterPicks(edit: String) throws {
        var emitted = LibraryFilterState()
        let state = LibraryFilterSheetState(panels: [.Genre, .Pages],
            filters: .init(pages: .init(min: 20, max: 300), genres: ["Opening pick"]), shownCount: 1,
            onFilterStateChanged: { emitted = $0 })
        state.toggle(.Genre, value: "Opening pick")
        state.toggle(.Genre, value: "Fantasy")
        switch edit {
        case "commit": state.pagesState.setText("100", upper: false); state.pagesState.commit(upper: false)
        case "slider":
            try state.pagesState.drag(libraryPageSliderPositions(range: .init(min: 100, max: 300)))
            try state.pagesState.finishDrag()
        default: state.pagesState.setIncludeUnknown(true)
        }
        #expect(state.filters.genres == ["Fantasy"])
        #expect(emitted.genres == ["Fantasy"])
        #expect(emitted.pages == (edit == "unknown" ? .init(min: 20, max: 300, includeUnknown: true) : .init(min: 100, max: 300)))
    }

    #if os(macOS)
    @Test func mountedSettingsRecomputesHostInputs() async throws {
        let state = LibraryTagsSettingsState(source: .GRIMMORY, items: [slice55Book()])
        let mount = ScreenTestMount(LibraryTagsSettingsContent(state: state).appTheme(DesignTokens.graphite))
        defer { mount.close() }
        try await Task.sleep(for: .milliseconds(50))
        #expect(state.model == nil)
        state.updateSortings([:])
        try await mount.settle { state.newEntries.map(\.name) == ["Japan"] }
        let sorting = LibraryTagSorting().with([.init(field: .TAG, name: "Japan", choice: .init(kind: .PLACE, region: .ASIA))])
        state.updateSortings([.GRIMMORY: sorting])
        try await mount.settle { state.newEntries.isEmpty && state.shownSorted.map(\.name) == ["Japan"] }
        state.setItems([slice55Book(tags: ["Japan", "Drama"])])
        try await mount.settle { state.newEntries.map(\.name) == ["Drama"] }
        state.selectSource(.LOCAL)
        try await mount.settle { state.model?.entries.isEmpty == true }
    }
    #endif

    @Test func groupedValuesSortTheirSingleRealTag() async throws {
        let books = [slice55Book(tags: ["19th century", "Tokyo"])]
        let sorting = LibraryTagSorting().with([
            .init(field: .TAG, name: "19th century", choice: .init(kind: .ERA)),
            .init(field: .TAG, name: "Tokyo", choice: .init(kind: .PLACE, region: .ASIA))])
        let changes = Mutex<[LibraryTagSortChange]>([])
        let facets = buildLibraryTagFilterFacets(items: books, filters: .init(), tagKindOf: sorting.kindOf)
        #expect(facets.times == ["1800s"] && facets.places.contains("Japan"))
        let state = LibraryFilterSheetState(panels: [.SetIn, .When, .Tag], facets: facets, shownCount: 1, source: .GRIMMORY)
        await state.updateTagContext(.init(sortingBySource: [.GRIMMORY: sorting], items: books,
            onSort: { _, value in changes.withLock { $0 += value } }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil))
        for (panel, value, real): (LibraryFilterPanel, String, String) in [(.When, "1800s", "19th century"), (.SetIn, "Japan", "Tokyo")] {
            state.setFindQuery(value)
            let match = try #require(state.findGroups.flatMap(\.matches).first { $0.panel == panel })
            #expect(match.value == value)
            let action = try #require(state.tagSortAction(match.panel, value: match.value))
            action()
            let sheet = try #require(state.tagSheet)
            #expect(sheet.target == .init(source: .GRIMMORY, field: .TAG, name: real))
            try await sheet.loadBooks(books)
            #expect(sheet.books.count == 1)
            sheet.selectKind(.THEME)
            let updated = sorting.with(changes.withLock { $0 })
            #expect(updated.kindOf(real) == .THEME)
            let updatedFacets = buildLibraryTagFilterFacets(items: books, filters: .init(), tagKindOf: updated.kindOf)
            #expect(updatedFacets.tags.contains(real))
            #expect(panel == .When ? !updatedFacets.times.contains(value) : !updatedFacets.places.contains(value))
            #expect(changes.withLock { $0.last?.name } == real)
            sheet.dismiss()
        }
        #expect(state.filters.isEmpty)
    }

    @Test func groupedValuesWithSeveralTagsHaveNoActionButRealValuesKeepIt() async {
        let tags = ["19th century", "1850s", "Tokyo", "Kyoto", "Drama"]
        let sorting = LibraryTagSorting().with(tags.prefix(4).enumerated().map { index, name in
            .init(field: .TAG, name: name, choice: .init(kind: index < 2 ? .ERA : .PLACE, region: index < 2 ? nil : .ASIA))
        })
        let state = LibraryFilterSheetState(panels: [.SetIn, .When, .Tag], shownCount: 1, source: .GRIMMORY)
        await state.updateTagContext(.init(sortingBySource: [.GRIMMORY: sorting], items: [slice55Book(tags: tags)],
            onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil))
        for (panel, value): (LibraryFilterPanel, String) in [(.When, "1800s"), (.SetIn, "Japan"), (.Tag, "Missing")] {
            #expect(state.tagSortAction(panel, value: value) == nil)
            state.openTagSort(panel, value: value)
            #expect(state.tagSheet == nil)
        }
        #expect(state.tagSortAction(.Tag, value: "Drama") != nil)
        #expect(state.tagSortAction(.SetIn, value: "Tokyo") != nil)
        await state.updateTagContext(.init(sortingBySource: [.GRIMMORY: sorting], items: [slice55Book(tags: tags + ["Japan"])],
            onSort: { _, _ in }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil))
        state.tagSortAction(.SetIn, value: "Japan")?()
        #expect(state.tagSheet?.target == .init(source: .GRIMMORY, field: .TAG, name: "Japan"))
    }

    @Test func groupedLocationPreservesFieldAndIgnoresOtherSources() async throws {
        let location = slice55Book(source: .KAVITA).copy {
            $0.bookMetadata = nil; $0.comicMetadata = .init(locations: ["Tokyo"])
        }
        let books = [location, location.copy { $0.id = "another" }, slice55Book(tags: ["Kyoto"])]
        let changes = Mutex<[LibraryTagSortChange]>([])
        let state = LibraryFilterSheetState(panels: [.SetIn], shownCount: 2, source: .KAVITA)
        await state.updateTagContext(.init(sortingBySource: [:], items: books,
            onSort: { _, value in changes.withLock { $0 += value } }, coverImageUrlProvider: { _, _ in nil }, onOpenTagSettings: nil))
        state.tagSortAction(.SetIn, value: "Japan")?()
        let sheet = try #require(state.tagSheet)
        #expect(sheet.target == .init(source: .KAVITA, field: .LOCATION, name: "Tokyo"))
        try await sheet.loadBooks(books)
        #expect(sheet.books.count == 2)
        sheet.selectRegion(.ASIA)
        #expect(LibraryTagSorting().with(changes.withLock { $0 }).regionOfLocation("Tokyo") == .ASIA)
    }
}
