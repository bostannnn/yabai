import Foundation
import Testing
@testable import CoreModel

struct LibraryViewTest {
  let every: [LibraryView] = [.All, .InProgress, .NotStarted, .OnThisDevice, .Library("1"), .Library("2")]

  @Test func onlyServersWithLibrariesOfferThem() {
    #expect(libraryViews(.KAVITA, libraryIds: ["1", "2"]) == every)
    #expect(libraryViews(.KAVITA, libraryIds: ["1"]) == Array(every.prefix(4)))
    #expect(libraryViews(.GRIMMORY, libraryIds: ["1", "2"]) == Array(every.prefix(4)))
    #expect(libraryViews(.LOCAL, libraryIds: ["1", "2"]) == Array(every.prefix(3)))
  }

  @Test func viewRoundTripsWhateverWasFilteredBefore() {
    let before: [LibraryFilterState] = [
      .init(), .init(readingStatuses: [.FINISHED], genres: ["Fantasy"]),
      .init(readingStatuses: ModelOrderedSet(LibraryReadingStatus.allCases)),
      .init(libraries: ["2"], fileLocations: [.LOCAL], readingStatuses: [.IN_PROGRESS], authors: ["Ursula K. Le Guin"])
    ]
    for filters in before {
      for source in SourceType.allCases {
        for view in libraryViews(source, libraryIds: ["1", "2"]) {
          let result = filters.withView(view, source: source)
          #expect(result.libraryView(source) == view)
          #expect(result.genres == filters.genres && result.authors == filters.authors)
        }
      }
    }
  }

  @Test func pickingTheSameViewChangesNothing() {
    let filters = LibraryFilterState(fileLocations: [.LOCAL], readingStatuses: [.IN_PROGRESS])
    #expect(filters.withView(.InProgress, source: .KAVITA) == filters)
    #expect(filters.withView(.All, source: .KAVITA).isEmpty)
  }

  @Test func finishedTwoStatusesAndNotDownloadedAreFiltersOverAllBooks() {
    let filters: [LibraryFilterState] = [
      .init(readingStatuses: [.FINISHED]), .init(readingStatuses: [.NOT_STARTED, .IN_PROGRESS]),
      .init(fileLocations: [.SERVER]), .init(libraries: ["1", "2"])
    ]
    for filter in filters { #expect(filter.libraryView(.KAVITA) == .All) }
    #expect(filters[0].withView(.All, source: .KAVITA) == filters[0])
    #expect(LibraryFilterState(libraries: ["1"]).libraryView(.GRIMMORY) == .All)
  }

  @Test func viewMapIsBuiltAfterTheCatalogPass() throws {
    let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
      .deletingLastPathComponent().appendingPathComponent("Sources/CoreModel/LibraryView.swift")
    let code = try String(contentsOf: source, encoding: .utf8)
    let loop = try #require(code.range(of: "for item in items {"))
    let end = try #require(code.range(of: "\n  }", range: loop.upperBound..<code.endIndex))
    let body = code[loop.upperBound..<end.lowerBound]
    for key in ["InProgress", "NotStarted", "OnThisDevice"] {
      #expect(!body.contains("[.\(key)"))
    }
  }

  @Test func menuCountsWhatEachViewShows() {
    let statuses: [LibraryReadingStatus?] = LibraryReadingStatus.allCases + [nil]
    let items = (0..<23).map { i in
      ReadableItem(id: "item:\(i)", sourceType: .KAVITA, libraryId: "\(1 + i % 2)",
                   title: "Book \(i)", format: i % 3 == 0 ? .PDF : .EPUB)
    }
    let downloaded = ModelStringSet(items.enumerated().filter { $0.offset % 5 == 0 }.map { $0.element.id })
    func status(_ item: ReadableItem) -> LibraryReadingStatus? {
      statuses[(items.firstIndex(of: item) ?? 0) % statuses.count]
    }
    let counts = buildContextualLibraryFilterFacets(items: items, filters: .init(formats: [.PDF]),
      downloadedRemoteItemIds: downloaded, readingStatusProvider: status).counts.views
    for view in every {
      let alone = LibraryFilterState().withView(view, source: .KAVITA)
      let grid = applyLibraryFilters(items: items, filters: alone, downloadedRemoteItemIds: downloaded,
                                     readingStatusProvider: status)
      #expect(grid.count == counts[view])
    }
  }

  @Test func viewsRespectLiteralIdentifiersAndDoNotMakeFacetsNonEmpty() {
    let ids = ["é", "e\u{301}"]
    let counts = LibraryFilterFacetCounts(views: [.Library(ids[0]): 1, .Library(ids[1]): 2])
    #expect(counts.views.count == 2 && counts.isEmpty)
    #expect(counts.views.keys == ids.map(LibraryView.Library))
  }
}
