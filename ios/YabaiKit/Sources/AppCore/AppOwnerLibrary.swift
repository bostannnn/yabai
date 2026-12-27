import CoreCommon
import CoreModel
import FeatureJournal
import FeatureLibrary
import FeatureNavigation
import FeatureSettings

@MainActor struct AppOwnerLibrary {
  let services: AppStateServices
  let state: AppStatePublication
  private let journalWrites: JournalWriteQueue

  init(services: AppStateServices, state: AppStatePublication) {
    self.services = services
    self.state = state
    journalWrites = (services.journal as? any OrderedJournalRecorder)?.journalWrites ?? JournalWriteQueue()
  }

  func move(_ source: SourceType, _ direction: SourceOrderMoveDirection) {
    services.initial.navigation.moveSource(
      currentState: state.uiState, updateState: state.update, scope: state.scope,
      sourceType: source, direction: direction)
  }

  func reorder(_ sources: [SourceType]) {
    services.initial.navigation.reorderSources(
      currentState: state.uiState, updateState: state.update, scope: state.scope, sourceOrder: sources)
  }

  func filters(_ filters: LibraryFilterState, source: SourceType?, persist: Bool) {
    services.browse.onLibraryFiltersChanged(
      currentState: state.uiState, updateState: state.update, scope: state.scope,
      filters: filters, sourceType: source, persist: persist)
  }

  func clearFilters() {
    services.browse.clearLibraryFilters(
      currentState: state.uiState, updateState: state.update, scope: state.scope)
  }

  func sort(_ sort: LibrarySortMode) {
    services.browse.onLibrarySortModeChanged(
      currentState: state.uiState, updateState: state.update, scope: state.scope, sortMode: sort)
    services.reader.clearLibraryScrollPosition(contextKey: state.uiState.libraryScrollContextKey)
    state.change { $0.libraryScrollToTopRequest &+= 1 }
  }

  func filterPanels(_ source: SourceType, _ panels: [LibraryFilterPanel]) {
    services.browse.onLibraryFilterPanelsChanged(
      currentState: state.uiState, updateState: state.update, scope: state.scope,
      sourceType: source, panels: panels)
  }

  func badges(_ roots: [ReadableItem]) async throws -> LibraryWindowBadges {
    let current = state.uiState
    return try await services.badges.resolve(
      source: current.selectedSource, rootItems: roots, ratingByItemId: current.journalRatingByItemId(),
      downloadingItemIds: current.downloadingRemoteItemIds)
  }

  func save(_ item: JournalItemRef, _ rating: Int?, _ review: String) {
    journalWrites.enqueue(itemId: item.itemId, launch: state.scope.launch) { [save = services.saveEntry] in
      try await save(item: item, rating: rating, reviewText: review)
    }
  }

  func deleteJournal(_ id: String) {
    journalWrites.enqueue(itemId: id, launch: state.scope.launch) { [journal = services.journal] in
      try await journal.deleteItemJournal(itemId: id)
    }
  }
}
