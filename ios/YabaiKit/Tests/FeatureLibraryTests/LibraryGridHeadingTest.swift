import CoreModel
import Testing

@testable import FeatureLibrary

struct LibraryGridHeadingTest {
  @Test("catalog kind is books, comics, or both") func kinds() {
    #expect(libraryCatalogKind(items: [item("a", .EPUB), item("b", .PDF)]) == .Books)
    #expect(libraryCatalogKind(items: [item("a", .CBZ)]) == .Comics)
    #expect(libraryCatalogKind(items: [item("a", .EPUB), item("b", .CBR)]) == .Mixed)
    #expect(libraryCatalogKind(items: []) == .Books)
  }
  private let inProgress = LibraryFilterState(readingStatuses: [.IN_PROGRESS])
  private let genre = LibraryFilterState(genres: ["Fantasy"])

  @Test func whole() {
    let books = heading(.Books, shown: 180, total: 1474)
    #expect(books.title == "All books" && books.count == "1,474")
    #expect(heading(.Mixed, shown: 3, total: 3).title == "All titles")
  }

  @Test func filtersKeepViewNameAndCountAgainstWhatItHolds() {
    let filtered = heading(.Comics, genre, shown: 304, total: 1474)
    #expect(filtered.title == "All comics" && filtered.count == "304 of 1,474")
    #expect(heading(.Books, genre, shown: 12, total: 12).count == "12")
    let narrowed = heading(.Books, inProgress.copy { $0.genres = genre.genres }, shown: 2, total: 1474)
    #expect(narrowed.title == "In progress" && narrowed.count == "2 of 8")
  }

  @Test func viewAlone() {
    let states: [(String, LibraryFilterState)] = [
      ("In progress", inProgress), ("Not started", .init(readingStatuses: [.NOT_STARTED])),
      ("On this device", .init(fileLocations: [.LOCAL])), ("Manga", .init(libraries: ["2"]))
    ]
    for (name, filters) in states {
      let result = heading(.Books, filters, shown: 8, total: 1474)
      #expect(result.title == name && result.count == "8")
      #expect(result.choices.filter(\.selected).map(\.title) == [name])
    }
    #expect(heading(.Books, .init(readingStatuses: [.FINISHED]), shown: 8, total: 1474).title == "All books")
  }

  @Test func choicesAndCounts() {
    let filters = inProgress.copy { $0.genres = genre.genres }
    let choices = heading(.Books, filters, shown: 2, total: 1474).choices
    #expect(choices.map(\.title) == ["All books", "In progress", "Not started", "On this device", "Comics", "Manga"])
    #expect(choices.map(\.count) == ["1,474", "8", "1,400", "0", "474", "1,000"])
    #expect(choices.filter { !$0.enabled }.map(\.title) == ["On this device"])
    #expect(choices.first?.filters == genre)
    #expect(choices[1].filters == filters)
    let loading = heading(.Books, shown: nil, total: nil, counts: [:]).choices
    #expect(loading.allSatisfy { $0.enabled && $0.count == nil })
    let empty = heading(.Books, inProgress, shown: 0, total: 1, counts: [.InProgress: 0])
    #expect(empty.choices[1].selected && empty.choices[1].enabled)
  }

  @Test func search() {
    #expect(heading(.Books, inProgress, search: true, shown: 2, total: 1474) == .init(title: "Results", count: "2"))
  }

  @Test func listFiltersHaveNoMenu() {
    #expect(heading(.Books, inProgress, forList: true, shown: 8, total: 1474) == .init(title: "All books", count: "8 of 1,474"))
  }

  @Test func loading() {
    let value = heading(.Comics, shown: nil, total: nil)
    #expect(value.title == "All comics" && value.count == nil)
    #expect(heading(.Comics, inProgress, shown: nil, total: nil).count == nil)
  }

  @Test func empty() {
    for filters in [LibraryFilterState(), inProgress] {
      #expect(heading(.Books, filters, shown: 0, total: 0) == .init(title: "All titles", count: nil))
    }
    #expect(heading(.Books, search: true, shown: 0, total: 0).count == "0")
    #expect(heading(.Comics, genre, shown: 0, total: 3).count == "0 of 3")
  }

  @MainActor @Test func chipsAndEmptyView() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home")
    input.filters = inProgress.copy { $0.genres = genre.genres }
    input.filterPanels = [.ReadingStatus, .Genre]
    input.totalItemCount = 8
    let state = LibraryScreenState(input: input)
    #expect(state.appliedFilterValues.map(\.label) == ["Fantasy"])
    #expect(state.appliedFilterCount == 1)
    #expect(state.appliedFilterValues.first?.without.libraryView(.KAVITA) == .InProgress)
    input.searchQuery = "a"
    #expect(LibraryScreenState(input: input).appliedFilterValues.map(\.label) == ["In progress", "Fantasy"])
    #expect(emptyViewCopy(.InProgress)?.0 == "Nothing in progress")
    #expect(emptyViewCopy(.All) == nil)
    #expect(emptyViewCopy(.NotStarted)?.0 == "You have started everything")
    #expect(emptyViewCopy(.OnThisDevice)?.0 == "Nothing on this device yet")
    input.searchQuery = ""
    input.totalItemCount = 0
    state.update(input)
    #expect(!state.filtersExplainEmptyGrid && state.showsEmptyCatalog)
  }

  @MainActor @Test func cachedHeadingTracksViewInputsEvenWhenTheTotalDoesNotChange() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home")
    input.totalItemCount = 8
    input.filterFacets.counts.views = [.All: 8, .Library("1"): 6, .Library("2"): 2]
    input.libraryTitlesById = ["1": "Books", "2": "Comics"]
    let screen = LibraryScreenState(input: input)
    #expect(screen.gridHeading()?.choices.last?.count == "2")
    input.filterFacets.counts.views[.Library("2")] = 3
    screen.update(input)
    #expect(screen.gridHeading()?.choices.last?.count == "3")
    input.filters = .init(libraries: ["2"])
    screen.update(input)
    #expect(screen.gridHeading()?.title == "Comics")
    input.libraryTitlesById["2"] = "Night Comics"
    screen.update(input)
    #expect(screen.gridHeading()?.title == "Night Comics")
    input.source = .GRIMMORY
    screen.update(input)
    #expect(screen.gridHeading()?.view == .All)
    #expect(screen.gridHeading()?.choices.count == 4)
    input.filterListMode = .init(title: "List", primaryLabel: "Save", onPrimary: {}, onCancel: {})
    screen.update(input)
    #expect(screen.gridHeading()?.choices.isEmpty == true)
  }

  @MainActor @Test func displacedHiddenLibraryIsRemovableAndNamedInSavedRules() {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home")
    input.totalItemCount = 2
    input.filterPanels = [.ReadingStatus]
    input.libraryTitlesById = ["1": "Shelf 1"]
    input.filters = .init(libraries: ["1"])
    let screen = LibraryScreenState(input: input)
    #expect(screen.appliedFilterCount == 0)
    let sheet = LibraryFilterSheetState(panels: input.filterPanels, filters: input.filters, shownCount: 1)
    #expect(sheet.anyApplied)
    sheet.clearAll()
    #expect(!sheet.anyApplied)
    input.filters.readingStatuses = [.IN_PROGRESS]
    screen.update(input)
    #expect(screen.appliedFilterCount == 1)
    #expect(screen.appliedFilterValues.map(\.label) == ["Shelf 1"])
    let rules = appliedLibraryFilters(state: input.filters, panels: input.filterPanels,
                                      libraryTitlesById: input.libraryTitlesById)
    #expect(rules.map(\.label) == ["In progress", "Shelf 1"])
    screen.tapAppliedFilter(at: 0)
    #expect(screen.saved.isFilterSheetOpen && screen.saved.openFilterPanel == nil)
    var removed: LibraryFilterState?
    screen.callbacks.onFilterStateChanged = { removed = $0 }
    screen.removeAppliedFilter(at: 0)
    #expect(removed == inProgress)
  }

  @MainActor @Test func partialCountsAndEmptySelectedLibrary() throws {
    var input = LibraryScreenInput(source: .KAVITA, browseContextKey: "home")
    input.catalogCountKnown = false
    input.totalItemCount = 1
    input.filterFacets.counts.views = [.All: 1, .InProgress: 0, .Library("1"): 1]
    input.libraryTitlesById = ["1": "Shelf 1", "2": "Shelf 2"]
    input.filters = .init(libraries: ["2"])
    let screen = LibraryScreenState(input: input)
    let loading = try #require(screen.gridHeading())
    #expect(loading.count == nil && loading.choices.allSatisfy { $0.count == nil && $0.enabled })
    input.catalogCountKnown = true
    for name in ["Shelf 2", "Library"] {
      if name == "Library" { input.libraryTitlesById["2"] = nil }
      screen.update(input)
      let heading = try #require(screen.gridHeading())
      #expect(heading.title == name && heading.count == "0")
      #expect(heading.choices.filter(\.selected).map(\.title) == [name])
      #expect(heading.choices.contains { $0.selected && $0.enabled && $0.count == "0" })
      #expect(heading.choices.contains { $0.view == .InProgress && !$0.enabled })
    }
    input.filters = .init()
    screen.update(input)
    #expect(screen.gridHeading()?.choices.contains { $0.view == .Library("2") } == false)
  }

  private func heading(
    _ kind: LibraryCatalogKind, _ filters: LibraryFilterState = .init(), search: Bool = false,
    forList: Bool = false, shown: Int?, total: Int?,
    counts: ModelOrderedMap<LibraryView, Int> = [.All: 1474, .InProgress: 8, .NotStarted: 1400,
      .OnThisDevice: 0, .Library("2"): 1000, .Library("7"): 474]
  ) -> LibraryGridHeading {
    libraryGridHeading(kind: kind, source: .KAVITA, filters: filters, searchActive: search,
                       choosesView: !forList, viewCounts: counts, libraryTitlesById: ["2": "Manga", "7": "Comics"],
                       shownCount: shown, totalCount: total, locale: libraryTestLocale)
  }
  private func item(_ id: String, _ format: FormatType) -> ReadableItem {
    ReadableItem(
      id: id, sourceType: .LOCAL, libraryId: "local", title: "Item \(id)", format: format)
  }
}
