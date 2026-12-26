import CoreModel
import Foundation

public struct LibraryDerivedStateInput: Hashable, Sendable, ModelCopying {
  public var selectedSource: SourceType
  public var libraries: [Library]
  public var items: [ReadableItem]
  public var selectedLibraryFilters: LibraryFilterState
  public var selectedLibrarySearchQuery: String
  public var selectedLibrarySortMode: LibrarySortMode
  public var selectedLibrarySortReversed: Bool
  public var progressByItemId: ModelStringMap<ItemProgressSummary>
  public var ratingByItemId: ModelStringMap<Int>
  public var downloadedRemoteItemIds: ModelStringSet
  public var locallyAvailableRemoteItemIds: ModelStringSet
  public var downloadingRemoteItemIds: ModelStringSet
  public var selectedSeriesKeys: ModelOrderedMap<SourceType, String>
  public var orderedItemScope: LibraryOrderedItemScope?
  public var pagedGridActive: Bool
  public init(
    selectedSource: SourceType, libraries: [Library], items: [ReadableItem],
    selectedLibraryFilters: LibraryFilterState = LibraryFilterState(),
    selectedLibrarySearchQuery: String = "",
    selectedLibrarySortMode: LibrarySortMode = defaultLibrarySortMode,
    selectedLibrarySortReversed: Bool = false,
    progressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    ratingByItemId: ModelStringMap<Int> = [:], downloadedRemoteItemIds: ModelStringSet = [],
    locallyAvailableRemoteItemIds: ModelStringSet = [],
    downloadingRemoteItemIds: ModelStringSet = [],
    selectedSeriesKeys: ModelOrderedMap<SourceType, String> = [:],
    orderedItemScope: LibraryOrderedItemScope? = nil,
    pagedGridActive: Bool = false
  ) {
    self.selectedSource = selectedSource
    self.libraries = libraries
    self.items = items
    self.selectedLibraryFilters = selectedLibraryFilters
    self.selectedLibrarySearchQuery = selectedLibrarySearchQuery
    self.selectedLibrarySortMode = selectedLibrarySortMode
    self.selectedLibrarySortReversed = selectedLibrarySortReversed
    self.progressByItemId = progressByItemId
    self.ratingByItemId = ratingByItemId
    self.downloadedRemoteItemIds = downloadedRemoteItemIds
    self.locallyAvailableRemoteItemIds = locallyAvailableRemoteItemIds
    self.downloadingRemoteItemIds = downloadingRemoteItemIds
    self.selectedSeriesKeys = selectedSeriesKeys
    self.orderedItemScope = orderedItemScope
    self.pagedGridActive = pagedGridActive
  }
}
public struct LibraryDerivedState: Hashable, Sendable, ModelCopying {
  public var sourceItems: [ReadableItem]
  public var selectedLibraryFilterFacets: LibraryFilterFacets
  public var selectedSourceLibraryTitlesById: ModelStringMap<String>
  public var displayProgressByItemId: ModelStringMap<ItemProgressSummary>
  public var displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState>
  public var pageCountByItemId: ModelStringMap<Int>
  public var readingStatusByItemId: ModelStringMap<LibraryReadingStatus>
  public var remoteDownloadActionAvailability: RemoteDownloadActionAvailability
  public var visibleItems: [ReadableItem]
  public var libraryBrowseContextKey: String
  public var hasAllBadges: Bool
  public init(
    sourceItems: [ReadableItem] = [],
    selectedLibraryFilterFacets: LibraryFilterFacets = LibraryFilterFacets(),
    selectedSourceLibraryTitlesById: ModelStringMap<String> = [:],
    displayProgressByItemId: ModelStringMap<ItemProgressSummary> = [:],
    displayRatingByItemId: ModelStringMap<LibraryRatingBadgeState> = [:],
    pageCountByItemId: ModelStringMap<Int> = [:],
    readingStatusByItemId: ModelStringMap<LibraryReadingStatus> = [:],
    remoteDownloadActionAvailability: RemoteDownloadActionAvailability =
      RemoteDownloadActionAvailability(), visibleItems: [ReadableItem] = [],
    libraryBrowseContextKey: String = "", hasAllBadges: Bool = true
  ) {
    self.sourceItems = sourceItems
    self.selectedLibraryFilterFacets = selectedLibraryFilterFacets
    self.selectedSourceLibraryTitlesById = selectedSourceLibraryTitlesById
    self.displayProgressByItemId = displayProgressByItemId
    self.displayRatingByItemId = displayRatingByItemId
    self.pageCountByItemId = pageCountByItemId
    self.readingStatusByItemId = readingStatusByItemId
    self.remoteDownloadActionAvailability = remoteDownloadActionAvailability
    self.visibleItems = visibleItems
    self.libraryBrowseContextKey = libraryBrowseContextKey
    self.hasAllBadges = hasAllBadges
  }
}

extension LibraryDerivedStateInput {
  internal var literalSeriesKeys: ModelOrderedMap<SourceType, [UInt16]> {
    ModelOrderedMap(selectedSeriesKeys.map { ($0.key, textKey($0.value)) })
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.selectedSource == rhs.selectedSource
      && lhs.libraries == rhs.libraries
      && lhs.items == rhs.items
      && lhs.selectedLibraryFilters == rhs.selectedLibraryFilters
      && textKey(lhs.selectedLibrarySearchQuery) == textKey(rhs.selectedLibrarySearchQuery)
      && lhs.selectedLibrarySortMode == rhs.selectedLibrarySortMode
      && lhs.selectedLibrarySortReversed == rhs.selectedLibrarySortReversed
      && lhs.progressByItemId == rhs.progressByItemId
      && lhs.ratingByItemId == rhs.ratingByItemId
      && lhs.downloadedRemoteItemIds == rhs.downloadedRemoteItemIds
      && lhs.locallyAvailableRemoteItemIds == rhs.locallyAvailableRemoteItemIds
      && lhs.downloadingRemoteItemIds == rhs.downloadingRemoteItemIds
      && lhs.literalSeriesKeys == rhs.literalSeriesKeys
      && lhs.orderedItemScope == rhs.orderedItemScope
      && lhs.pagedGridActive == rhs.pagedGridActive
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.selectedSource)
    hasher.combine(self.libraries)
    hasher.combine(self.items)
    hasher.combine(self.selectedLibraryFilters)
    hasher.combine(textKey(self.selectedLibrarySearchQuery))
    hasher.combine(self.selectedLibrarySortMode)
    hasher.combine(self.selectedLibrarySortReversed)
    hasher.combine(self.progressByItemId)
    hasher.combine(self.ratingByItemId)
    hasher.combine(self.downloadedRemoteItemIds)
    hasher.combine(self.locallyAvailableRemoteItemIds)
    hasher.combine(self.downloadingRemoteItemIds)
    hasher.combine(literalSeriesKeys)
    hasher.combine(self.orderedItemScope)
    hasher.combine(self.pagedGridActive)
  }
}

extension LibraryDerivedState {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.sourceItems == rhs.sourceItems
      && lhs.selectedLibraryFilterFacets == rhs.selectedLibraryFilterFacets
      && ModelStringMap(lhs.selectedSourceLibraryTitlesById.map { ($0.key, textKey($0.value)) })
        == ModelStringMap(rhs.selectedSourceLibraryTitlesById.map { ($0.key, textKey($0.value)) })
      && lhs.displayProgressByItemId == rhs.displayProgressByItemId
      && lhs.displayRatingByItemId == rhs.displayRatingByItemId
      && lhs.pageCountByItemId == rhs.pageCountByItemId
      && lhs.readingStatusByItemId == rhs.readingStatusByItemId
      && lhs.remoteDownloadActionAvailability == rhs.remoteDownloadActionAvailability
      && lhs.visibleItems == rhs.visibleItems
      && textKey(lhs.libraryBrowseContextKey) == textKey(rhs.libraryBrowseContextKey)
      && lhs.hasAllBadges == rhs.hasAllBadges
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.sourceItems)
    hasher.combine(self.selectedLibraryFilterFacets)
    hasher.combine(
      ModelStringMap(self.selectedSourceLibraryTitlesById.map { ($0.key, textKey($0.value)) }))
    hasher.combine(self.displayProgressByItemId)
    hasher.combine(self.displayRatingByItemId)
    hasher.combine(self.pageCountByItemId)
    hasher.combine(self.readingStatusByItemId)
    hasher.combine(self.remoteDownloadActionAvailability)
    hasher.combine(self.visibleItems)
    hasher.combine(textKey(self.libraryBrowseContextKey))
    hasher.combine(self.hasAllBadges)
  }
}
