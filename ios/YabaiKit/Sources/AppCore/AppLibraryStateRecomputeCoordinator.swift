import CoreCommon
import FeatureLibrary
import FeatureLibraryShelves

public typealias LibraryStatePublisher = @MainActor @Sendable (AppUiState) -> Void

@MainActor public final class AppLibraryStateRecomputeCoordinator {
  let computer: LibraryDerivedStateComputer
  private let shelfComputer: LibraryShelvesStateComputer
  private let resolver: (any LibraryShelvesInputResolver)?
  private let pending: AppLibraryPendingRecompute
  private let commit = AppLibraryPresentationCommit()

  public init(
    libraryDerivedStateComputer: LibraryDerivedStateComputer,
    libraryShelvesStateComputer: LibraryShelvesStateComputer,
    shelvesInputResolver: (any LibraryShelvesInputResolver)? = nil
  ) {
    computer = libraryDerivedStateComputer
    shelfComputer = libraryShelvesStateComputer
    resolver = shelvesInputResolver
    pending = AppLibraryPendingRecompute(computer, shelfComputer, resolver)
  }

  @discardableResult public func initialize(baseState: AppUiState) throws -> AppUiState {
    let baseState = baseState.withSeriesFiltersApart()
    let derived = try computer.computeQuick(baseState.toLibraryDerivedStateInput())
    let projected = baseState.withLibraryDerivedState(derived)
    let reserve = projected.shouldReserveLibraryShelvesSlot
    let computed =
      reserve ? shelfComputer.compute(projected.toLibraryShelvesInput()) : LibraryShelvesState()
    let state = commit.present(projected.withLibraryShelvesState(computed))
    commit.derivedKey = baseState.libraryDerivedStateSignature
    commit.derived = derived
    commit.shelvesKey = reserve ? projected.libraryShelvesStateSignature : nil
    commit.shelves = reserve ? computed : nil
    commit.retained.retain(state)
    commit.latest = state
    return state
  }

  public func seedColdStartShelves(scope: TaskScope, publishState: @escaping LibraryStatePublisher)
  {
    guard let state = commit.latest, state.shouldReserveLibraryShelvesSlot,
      !state.isSelectedSourceHydrated, let resolver
    else { return }
    scope.launch { [shelfComputer, commit] in
      try Task.checkCancellation()
      guard let input = try await resolver.resolve(state: state) else { return }
      let shelves = shelfComputer.compute(input)
      guard shelves.hasContent else { return }
      try await MainActor.run {
        try Task.checkCancellation()
        guard let latest = commit.latest, !latest.isSelectedSourceHydrated,
          latest.shouldReserveLibraryShelvesSlot,
          latest.selectedSource == state.selectedSource
        else { return }
        commit.shelvesKey = latest.libraryShelvesStateSignature
        commit.shelves = shelves
        commit.publish(commit.present(commit.merge(latest)), to: publishState)
      }
    }
  }

  public func updateState(
    currentState: AppUiState, transform: (AppUiState) -> AppUiState, scope: TaskScope,
    publishState: @escaping LibraryStatePublisher
  ) throws {
    let previous = commit.latest ?? currentState
    let base = transform(previous)
    commit.latest = base
    let active = base.isLibraryPresentationActive
    let d = base.libraryDerivedStateSignature
    let s = base.libraryShelvesStateSignature
    let derived = active && d != commit.derivedKey ? d : nil
    let shelves = active && base.shouldReserveLibraryShelvesSlot && s != commit.shelvesKey ? s : nil

    guard derived != nil || shelves != nil else {
      pending.cancel()
      // Back can beat the worker for the series. In that case the cached projection
      // already matches the root, while the screen still shows the quick series result.
      let shown = base.withLibraryPresentation(currentState.libraryPresentation)
      commit.publish(
        commit.present(active ? commit.merge(shown) : shown),
        to: publishState)
      return
    }

    func schedule(_ shelfKey: AppLibraryShelvesStateSignature?) {
      pending.schedule(base: base, derivedKey: derived, shelvesKey: shelfKey, scope: scope) {
        [commit] computed in
        commit.apply(computed, derivedKey: derived, shelvesKey: shelfKey, to: publishState)
      }
    }

    if base.opensLibraryViewFrom(previous), let saved = commit.retained.presentationFor(base) {
      let opened = commit.present(commit.merge(base.withLibraryPresentation(saved)))
      schedule(shelves)
      commit.publish(opened, retain: false, to: publishState)
      return
    }
    let offMain = base.selectedSource.profile.libraryRecomputeOffMain
    if !offMain, pending.covers(derived, shelves) {
      let waiting = commit.present(base.withLibraryPresentation(previous.libraryPresentation))
      commit.publish(waiting, retain: false, to: publishState)
      return
    }
    if let shelves, offMain {
      schedule(shelves)
      return
    }
    if let shelves {
      commit.shelvesKey = shelves
      commit.shelves = shelfComputer.compute(base.toLibraryShelvesInput())
    }
    var projected = base
    if derived != nil {
      let quick = try computer.computeQuick(base.toLibraryDerivedStateInput())
      projected = base.withQuickLibraryDerivedState(quick, previousState: previous)
    }
    let next = commit.present(commit.merge(projected), withFallback: true)
    // Publishing comes last: the page may draw at once and ask for the next change from there.
    if derived == nil { pending.cancel() } else { schedule(nil) }
    commit.publish(next, to: publishState)
  }
}
