import Foundation
import Testing
@testable import CoreModel

struct LibraryFiltersFixtureTest {
  @Test(.enabled(if: fixtureExists("LibraryFilters")))
  func kotlinFixtures() throws {
    try runFixtures("LibraryFilters", handlers: [
      "LibraryFilterState.isEmpty": { i in
        try ((i.value("filters", LibraryFilterState.self)).isEmpty).fixtureJSON
      },
      "applyLibraryFilters": { i in
        let statuses = try i.value("readingStatusById", ModelStringMap<LibraryReadingStatus?>.self)
        let pages = try i.value("pageCountById", ModelStringMap<Int?>.self)
        return try applyLibraryFilters(
          items: i.value("items"), filters: i.value("filters"), 
          downloadedRemoteItemIds: i.value("downloadedRemoteItemIds"),
          readingStatusProvider: { statuses[$0.id] ?? nil },
          pageCountProvider: { pages[$0.id] ?? nil }).fixtureJSON
      },
      "buildContextualLibraryFilterFacets": { i in
        let statuses = try i.value("readingStatusById", ModelStringMap<LibraryReadingStatus?>.self)
        let pages = try i.value("pageCountById", ModelStringMap<Int?>.self)
        let sorting = try i.value("sorting", LibraryTagSorting.self)
        return try buildContextualLibraryFilterFacets(
          items: i.value("items"), filters: i.value("filters"), 
          downloadedRemoteItemIds: i.value("downloadedRemoteItemIds"),
          readingStatusProvider: { statuses[$0.id] ?? nil },
          pageCountProvider: { pages[$0.id] ?? nil }, tagKindOf: sorting.kindOf).fixtureJSON
      },
      "buildLibraryTagFilterFacets": { i in
        let statuses = try i.value("readingStatusById", ModelStringMap<LibraryReadingStatus?>.self)
        let pages = try i.value("pageCountById", ModelStringMap<Int?>.self)
        let sorting = try i.value("sorting", LibraryTagSorting.self)
        return try buildLibraryTagFilterFacets(
          items: i.value("items"), filters: i.value("filters"), tagKindOf: sorting.kindOf, 
          downloadedRemoteItemIds: i.value("downloadedRemoteItemIds"),
          readingStatusProvider: { statuses[$0.id] ?? nil },
          pageCountProvider: { pages[$0.id] ?? nil }).fixtureJSON
      },
      "buildLibraryFilterFacets": { i in
        try (buildLibraryFilterFacets(items: i.value("items"), downloadedRemoteItemIds: i.value("downloadedRemoteItemIds"))).fixtureJSON
      },
      "LibraryFilterFacets.withTagFacets": { i in
        try ((i.value("facets", LibraryFilterFacets.self)).withTagFacets(i.value("tagged"))).fixtureJSON
      },
      "LibraryFilterFacets.isEmpty": { i in
        try ((i.value("facets", LibraryFilterFacets.self)).isEmpty).fixtureJSON
      },
      "LibraryFilterState.visibleInPanels": { i in
        try ((i.value("filters", LibraryFilterState.self)).visibleInPanels(i.value("visiblePanels", [LibraryFilterPanel].self))).fixtureJSON
      },
      "LibraryBrowseChip.filterPanel": { i in
        try ((i.value("chip", LibraryBrowseChip.self)).filterPanel).fixtureJSON
      },
      "LibraryFilterState.filteringBy": { i in
        try ((i.value("filters", LibraryFilterState.self)).filteringBy(i.value("chip"))).fixtureJSON
      },
      "ReadableItemFacetMetadata.libraryFilterPlaces": { i in
        let sorting = try i.value("sorting", LibraryTagSorting.self)
        return try (i.value("metadata", ReadableItemFacetMetadata.self)).libraryFilterPlaces(sorting.kindOf).fixtureJSON
      },
      "ReadableItemFacetMetadata.libraryFilterTimes": { i in
        let sorting = try i.value("sorting", LibraryTagSorting.self)
        return try (i.value("metadata", ReadableItemFacetMetadata.self)).libraryFilterTimes(sorting.kindOf).fixtureJSON
      },
      "String.authorFacetKey": { i in
        try ((i.value("text", String.self)).authorFacetKey()).fixtureJSON
      },
      "applyLibrarySearch": { i in
        let policy = try i.value("tieBreaker", String?.self)
        let comparator: LibraryItemComparator?
        switch policy {
        case nil: comparator = nil
        case "idDescending": comparator = { a, b in textEquals(a.id, b.id) ? 0 : textLess(a.id, b.id) ? 1 : -1 }
        default: throw FixtureFailure("Unknown tieBreaker: \(String(describing: policy))")
        }
        return try applyLibrarySearch(items: i.value("items"), query: i.value("query"),
          tieBreaker: comparator, preserveInputOrder: i.value("preserveInputOrder")).fixtureJSON
      },
      "applyLibrarySort": { i in
        let pages = try i.value("pageCountById", ModelStringMap<Int?>.self)
        return try applyLibrarySort(items: i.value("items"), sortMode: i.value("sortMode"), reversed: i.value("reversed"),
          lastReadAtEpochMillisByItemId: i.value("lastReadAtEpochMillisByItemId"),
          pageCountOf: { pages[$0.id] ?? nil }).fixtureJSON
      },
      "ReadableItem.libraryAlphabetKey": { i in
        try ((i.value("item", ReadableItem.self)).libraryAlphabetKey(i.value("sortMode"))).fixtureJSON
      },
      "ReadableItem.librarySortIndexKey": { i in
        try ((i.value("item", ReadableItem.self)).librarySortIndexKey(i.value("sortMode"))).fixtureJSON
      },
    ])
  }
}
