import CoreCommon
import CoreModel
import FeatureDownloads
import Observation
import OSLog
import YabaiUI

/// A pending library computation may be ahead of the visible screen. Only a commit
/// changes the observation streams and saves the route, including the early shelf seed.
@MainActor @Observable final class AppStatePublication {
  // One live value, two dependencies. A page turn must still reach sync, journal
  // and list observers without rebuilding the navigation stack behind the reader.
  @ObservationIgnored private var current: AppUiState
  var uiState: AppUiState {
    access(keyPath: \.uiState)
    return current
  }
  var routeState: AppUiState {
    access(keyPath: \.routeState)
    return current
  }
  private(set) var downloadsSnapshot = DownloadEntriesSnapshot(entries: [])
  var isDownloadsSheetVisible = false
  @ObservationIgnored private var downloadNotice: (message: AppToastMessage, entryId: String?, host: AppToastState)?
  var importCount = 0
  let states: CurrentValueFlow<AppUiState>
  let items: CurrentValueFlow<[ReadableItem]>
  let scope: TaskScope
  private let factory: AppInitialUiStateFactory
  @ObservationIgnored private var lastDownloadedAvailabilitySignature: ModelStringSet?

  init(factory: AppInitialUiStateFactory, scope: TaskScope) throws {
    let initial = try factory.create()
    current = initial
    states = CurrentValueFlow(initial)
    items = CurrentValueFlow(initial.items)
    self.factory = factory
    self.scope = scope
  }

  // Keep the home pick only for the lifetime of a series opened from Lists.
  // Read the pending state inside the transform, since publication can lag navigation.
  @ObservationIgnored private var seriesHome: (source: SourceType, key: [UInt16], filters: LibraryFilterState)?

  var clearingListSeriesFilters: AppUiStateUpdater {
    { [weak self] clear in
      self?.update { current in
        let source = current.selectedSource
        guard let key = current.selectedSeriesKeys[source], !current.selectedLibraryFilters.isEmpty else { return current }
        self?.seriesHome = (source, textKey(key), current.selectedLibraryFilters)
        return clear(current)
      }
    }
  }

  private func restoringSeriesHome(_ next: AppUiState) -> AppUiState {
    guard let home = seriesHome else { return next }
    if next.libraryFiltersBySource[home.source]?.isEmpty == false {
      seriesHome = nil
      return next
    }
    guard next.selectedSource != home.source || next.selectedSeriesKeys[home.source].map(textKey) != home.key
    else { return next }
    seriesHome = nil
    var restored = next
    restored.libraryFiltersBySource[home.source] = home.filters
    return restored
  }

  var provider: AppUiStateProvider { { [states] in states.value } }
  var update: AppUiStateUpdater {
    { [weak self] transform in
      guard let self, !scope.isCancelled, !Task.isCancelled else { return }
      do {
        try factory.recompute.updateState(
          currentState: uiState, transform: { restoringSeriesHome(transform($0)) },
          scope: scope, publishState: publish)
      } catch LibraryProgressError.invalidPercentage {
        Self.log.error("Invalid progress percentage. Keeping the last library presentation.")
      } catch {
        if !isCancellation(error) { Self.log.error("Library update failed: \(error.localizedDescription)") }
      }
    }
  }

  private static let log = Logger(subsystem: "yabai", category: "AppState")

  var publish: LibraryStatePublisher {
    { [weak self] next in
      guard let self, !scope.isCancelled, !Task.isCancelled else { return }
      let changedItems = uiState.itemsIdentity !== next.itemsIdentity
      if current == next {
        current = next
      } else {
        withMutation(keyPath: \.uiState) {
          if next.isReaderProgressUpdate(from: current) {
            current = next
          } else {
            withMutation(keyPath: \.routeState) { current = next }
          }
        }
      }
      states.set(next)
      if changedItems { items.set(next.items) }
      saveRoute()
    }
  }

  func saveRoute() { factory.route.save(snapshot: uiState.toActiveRouteSnapshot()) }

  func change(_ edit: (inout AppUiState) -> Void) {
    update {
      var next = $0
      edit(&next)
      return next
    }
  }

  func showDownloadNotice(_ message: AppToastMessage, entryId: String?, host: AppToastState) {
    guard !isDownloadsSheetVisible else { return }
    // A fast download can finish before the enqueue callback reaches the main actor.
    if let entryId, downloadsSnapshot.entries.contains(where: { $0.id == entryId }),
      !downloadsSnapshot.activeEntries.contains(where: { $0.id == entryId }) { return }
    downloadNotice = (message, entryId, host)
    host.show(message)
  }

  func clearDownloadNotice() {
    guard let notice = downloadNotice else { return }
    downloadNotice = nil
    notice.host.dismiss(notice.message)
  }

  func receive(_ snapshot: DownloadEntriesSnapshot, refresh: ([ReadableItem]) -> Void) {
    guard !scope.isCancelled, !Task.isCancelled else { return }
    if let notice = downloadNotice {
      // Ignore older snapshots until the new entry appears. An already-queued notice
      // can represent several overlapping entries and has no single queue ID.
      if let id = notice.entryId {
        if (snapshot.entries.contains { $0.id == id } || downloadsSnapshot.entries.contains { $0.id == id }),
          !snapshot.activeEntries.contains(where: { $0.id == id }) { clearDownloadNotice() }
      } else if snapshot.activeEntries.isEmpty {
        clearDownloadNotice()
      }
    }
    downloadsSnapshot = snapshot
    change { $0.downloadingRemoteItemIds = snapshot.activeTrackedItemIds }
    let signature = snapshot.completionSignature
    guard signature != lastDownloadedAvailabilitySignature else { return }
    lastDownloadedAvailabilitySignature = signature
    refresh(uiState.items)
  }
}
