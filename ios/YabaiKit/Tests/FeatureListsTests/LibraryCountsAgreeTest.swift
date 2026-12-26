import CoreModel
import FeatureLibrary
import Testing
@testable import FeatureLists

struct LibraryCountsAgreeTest {
  let items: [ReadableItem]
  let progress: ModelStringMap<ItemProgressSummary>
  let onDevice: ModelStringSet
  init() {
    items = (0..<97).map { ReadableItem(id: "grimmory:\($0)", sourceType: .GRIMMORY,
      libraryId: "grimmory:1", title: "Book \($0)", format: .EPUB) }
    var summaries = ModelStringMap<ItemProgressSummary>()
    var local = ModelStringSet()
    for (index, item) in items.enumerated() {
      if index % 5 == 0 { local.insert(item.id) }
      let sample = index % 7
      if sample < 2 { continue }
      let fractions: [Float] = [0, 0, 0.004, 0.125, 0.4, 0.9995, 0.2]
      summaries[item.id] = .init(label: "", fraction: fractions[sample], currentPage: sample == 3 ? 1 : nil,
                                 pageCount: sample == 3 ? 8 : nil, lastReadAtEpochMillis: 1, isFinished: sample == 6)
    }
    progress = summaries
    onDevice = local
  }
  func library(_ filters: LibraryFilterState) throws -> LibraryDerivedState {
    try LibraryDerivedStateComputer().compute(.init(selectedSource: .GRIMMORY, libraries: [], items: items,
      selectedLibraryFilters: filters, progressByItemId: progress, downloadedRemoteItemIds: onDevice,
      locallyAvailableRemoteItemIds: onDevice))
  }

  @Test func everyViewAgreesWithGridFiltersAndSavedList() throws {
    let counts = try library(.init()).selectedLibraryFilterFacets.counts
    let elsewhere = try library(.init(readingStatuses: [.FINISHED])).selectedLibraryFilterFacets.counts
    for view in libraryViews(.GRIMMORY) {
      let filters = LibraryFilterState().withView(view, source: .GRIMMORY)
      let grid = try library(filters)
      let held = try #require(grid.selectedLibraryFilterFacets.counts.views[view])
      #expect(held > 0 && held == grid.visibleItems.count)
      #expect(elsewhere.views[view] == held)
      guard view != .All else { continue }
      let inFilters = view == .OnThisDevice ? counts.fileLocations[.LOCAL]
        : counts.readingStatuses[view == .InProgress ? .IN_PROGRESS : .NOT_STARTED]
      #expect(inFilters == held)
      let saved = try single([savedFilters(.GRIMMORY, filters)].withSmartBooks(items, progress, onDevice: onDevice))
      #expect(saved.entries.count == held)
    }
  }

  @Test func finishedHoldsWhatFiltersCallFinished() throws {
    let counts = try library(.init()).selectedLibraryFilterFacets.counts
    let done = try finishedBooks(items, progress, nowEpochMillis: 2)
    #expect(counts.readingStatuses[.FINISHED] == done.list.entries.count)
  }
}
