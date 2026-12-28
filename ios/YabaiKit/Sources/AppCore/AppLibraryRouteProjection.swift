import CoreModel
import FeatureSettings

extension AppUiState {
  // Keep the normal presentation comparison, including changes to the derived
  // grid and shelves that can arrive after their inputs have already changed.
  package func hasSameLibraryPresentation(as previous: Self) -> Bool {
    guard itemsIdentity === previous.itemsIdentity, librariesIdentity === previous.librariesIdentity,
      sharesCatalogStorage(sourceItems, previous.sourceItems),
      sharesCatalogStorage(visibleItems, previous.visibleItems)
    else { return false }

    var next = self
    var before = previous
    for (source, connection) in previous.connections {
      next.connections[source]?.syncProgressFraction = connection.syncProgressFraction
      next.connections[source]?.syncProgressLabel = connection.syncProgressLabel
    }

    // Equality normally converts every facet label and cold-start ID to UTF-16.
    // Prove these lists unchanged by storage before omitting them from that walk.
    for field in [\LibraryFilterFacets.libraries, \.authors, \.series, \.publishers, \.genres,
                  \.tags, \.languages, \.places, \.times, \.moods] {
      guard sharesCatalogStorage(next.selectedLibraryFilterFacets[keyPath: field],
                                 before.selectedLibraryFilterFacets[keyPath: field]) else { return false }
      next.selectedLibraryFilterFacets[keyPath: field] = []
      before.selectedLibraryFilterFacets[keyPath: field] = []
    }
    guard coldStartOrderedItemIdsBySource.count == previous.coldStartOrderedItemIdsBySource.count,
      coldStartOrderedItemIdsBySource.allSatisfy({ source, ids in
        previous.coldStartOrderedItemIdsBySource[source].map { sharesCatalogStorage(ids, $0) } == true
      })
    else { return false }
    next.coldStartOrderedItemIdsBySource = [:]
    before.coldStartOrderedItemIdsBySource = [:]
    return next == before
  }
}
