import FeatureLibrary
import FeatureLibraryShelves

/// The latest input may be ahead of the published screen. Only matching results can replace
/// either half of the presentation, and both are merged before a single publication.
@MainActor final class AppLibraryPresentationCommit {
  let retained = AppLibraryRetainedPresentations()
  var latest: AppUiState?
  var derivedKey: AppLibraryDerivedStateSignature?
  var derived: LibraryDerivedState?
  var shelvesKey: AppLibraryShelvesStateSignature?
  var shelves: LibraryShelvesState?

  func merge(_ state: AppUiState) -> AppUiState {
    var merged = state
    if let derived, state.libraryDerivedStateSignature == derivedKey {
      merged = merged.withLibraryDerivedState(derived)
    }
    if let shelves, state.libraryShelvesStateSignature == shelvesKey {
      merged = merged.withLibraryShelvesState(shelves)
    }
    return merged
  }

  func present(_ state: AppUiState, withFallback: Bool = false) -> AppUiState {
    let fallback = withFallback ? retainedShelvesStateFor(state) : nil
    let result: LibraryShelvesState
    if !state.shouldReserveLibraryShelvesSlot {
      result = .init()
    } else if state.shouldShowLibraryShelvesLoading {
      result = fallback ?? state.libraryShelvesState.asLoading()
    } else {
      result = state.libraryShelvesState.ready()
    }
    return state.withLibraryShelvesState(result)
  }

  private func retainedShelvesStateFor(_ state: AppUiState) -> LibraryShelvesState? {
    if shelvesKey?.selectedSource == state.selectedSource, shelvesKey?.items == state.itemsIdentity,
      let shelves, shelves.hasContent
    {
      return shelves.asLoading()
    }
    return retained.loadingRootShelvesFor(state)
  }

  func publish(_ state: AppUiState, retain: Bool = true, to sink: (AppUiState) -> Void) {
    latest = state
    if retain { retained.retain(state) }
    sink(state)
  }
  func apply(
    _ computed: AppLibraryComputedState, derivedKey: AppLibraryDerivedStateSignature?,
    shelvesKey: AppLibraryShelvesStateSignature?,
    to sink: (AppUiState) -> Void
  ) {
    guard let latest else { return }
    if let derivedKey, latest.libraryDerivedStateSignature == derivedKey {
      self.derivedKey = derivedKey
      derived = computed.derivedState
    }
    if let shelvesKey, latest.libraryShelvesStateSignature == shelvesKey {
      self.shelvesKey = shelvesKey
      shelves = computed.shelvesState
    }
    publish(present(merge(latest), withFallback: true), to: sink)
  }
}
