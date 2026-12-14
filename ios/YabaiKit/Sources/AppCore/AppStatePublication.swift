import CoreCommon
import CoreModel
import FeatureDownloads
import Observation
import OSLog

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

  var provider: AppUiStateProvider { { [states] in states.value } }
  var update: AppUiStateUpdater {
    { [weak self] transform in
      guard let self, !scope.isCancelled, !Task.isCancelled else { return }
      do {
        try factory.recompute.updateState(
          currentState: uiState, transform: transform, scope: scope, publishState: publish)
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

  func receive(_ snapshot: DownloadEntriesSnapshot, refresh: ([ReadableItem]) -> Void) {
    guard !scope.isCancelled, !Task.isCancelled else { return }
    downloadsSnapshot = snapshot
    change { $0.downloadingRemoteItemIds = snapshot.activeTrackedItemIds }
    let signature = snapshot.completionSignature
    guard signature != lastDownloadedAvailabilitySignature else { return }
    lastDownloadedAvailabilitySignature = signature
    refresh(uiState.items)
  }
}
