import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureLibraryShelves
import Foundation
import os

struct AppLibraryComputedState: Hashable, Sendable {
  let derivedState: LibraryDerivedState?
  let shelvesState: LibraryShelvesState?
}

@MainActor final class AppLibraryPendingRecompute {
  private var derived: AppLibraryDerivedStateSignature?
  private var shelves: AppLibraryShelvesStateSignature?
  private var job: Task<Void, Error>?
  private var generation: UInt64 = 0
  private let computer: LibraryDerivedStateComputer
  private let shelfComputer: LibraryShelvesStateComputer
  private let resolver: (any LibraryShelvesInputResolver)?

  init(
    _ computer: LibraryDerivedStateComputer, _ shelfComputer: LibraryShelvesStateComputer,
    _ resolver: (any LibraryShelvesInputResolver)?
  ) {
    self.computer = computer
    self.shelfComputer = shelfComputer
    self.resolver = resolver
  }
  func covers(_ d: AppLibraryDerivedStateSignature?, _ s: AppLibraryShelvesStateSignature?) -> Bool
  {
    job != nil && (d == nil || d == derived) && (s == nil || s == shelves)
  }
  func cancel() {
    generation &+= 1
    job?.cancel()
    job = nil
    derived = nil
    shelves = nil
  }
  func schedule(
    base: AppUiState, derivedKey: AppLibraryDerivedStateSignature?,
    shelvesKey: AppLibraryShelvesStateSignature?,
    scope: TaskScope, onComputed: @escaping @MainActor @Sendable (AppLibraryComputedState) -> Void
  ) {
    guard derivedKey != derived || shelvesKey != shelves else { return }
    cancel()
    derived = derivedKey
    shelves = shelvesKey
    let ticket = generation
    // A worker can finish immediately. Commit must hop to this actor, after job registration.
    job = scope.launch { [computer, shelfComputer, resolver, self] in
      do {
        try Task.checkCancellation()
        let start = ContinuousClock.now
        let projection = try derivedKey.map { _ in
          try computer.compute(base.toLibraryDerivedStateInput())
        }
        var computedShelves: LibraryShelvesState?
        if shelvesKey != nil {
          try Task.checkCancellation()
          let input = try await resolver?.resolve(state: base) ?? base.toLibraryShelvesInput()
          computedShelves = shelfComputer.compute(input)
        }
        let result = AppLibraryComputedState(derivedState: projection, shelvesState: computedShelves)
        try await self.finish(ticket, start, result, onComputed)
      } catch {
        await self.clearPending(ticket)
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        Logger(subsystem: "yabai", category: "Library").error("Library recompute failed")
      }
    }
  }
  private func clearPending(_ ticket: UInt64) {
    guard ticket == generation else { return }
    job = nil
    derived = nil
    shelves = nil
  }
  private func finish(
    _ ticket: UInt64, _ start: ContinuousClock.Instant, _ result: AppLibraryComputedState,
    _ onComputed: @MainActor @Sendable (AppLibraryComputedState) -> Void
  ) throws {
    try Task.checkCancellation()
    guard ticket == generation else { return }
    let elapsed = start.duration(to: .now)
    Logger(subsystem: "com.example.unifiedreader", category: "LibraryPerf").debug(
      "recompute.async total: \(elapsed.description) derived=\(result.derivedState != nil) shelves=\(result.shelvesState != nil)"
    )
    clearPending(ticket)
    onComputed(result)
  }
}
