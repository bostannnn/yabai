import CoreCommon
import CoreModel
import Foundation
import Synchronization

public final class TranslationSession: Sendable {
  private let service: TranslationService
  private let scope: TaskScope
  public let current = CurrentValueFlow<TextSelectionTranslation?>(nil)
  private struct Request: Equatable {
    let selection: ReaderTextSelection
    let from: String
    let to: String?
    let provider: TranslationProvider
    static func == (a: Self, b: Self) -> Bool {
      a.selection == b.selection && textEquals(a.from, b.from)
        && a.to.map(textKey) == b.to.map(textKey) && a.provider == b.provider
    }
  }
  private struct State {
    var pickedFrom: String?
    var pickedTo: String?
    var work: Task<Void, any Error>?
    var generation = UUID()
    var lastRequest: Request?
  }
  private let state = Mutex(State())
  public init(service: TranslationService, scope: TaskScope) {
    self.service = service
    self.scope = scope
  }

  public func open(selection: ReaderTextSelection) {
    service.start()
    show { state in
      state.pickedFrom = nil
      state.pickedTo = nil
      return selection
    }
  }
  public func follow(selection: ReaderTextSelection) {
    service.start()
    show { state in
      let now = current.value
      if now == nil || now?.selection.followsSelection == false {
        state.pickedFrom = nil
        state.pickedTo = nil
        return selection
      }
      return now?.selection != selection ? selection : nil
    }
  }
  public func close() {
    let old = state.withLock {
      let old = $0.work
      $0.work = nil
      $0.generation = UUID()
      current.set(nil)
      return old
    }
    old?.cancel()
  }
  public func pickFrom(tag: String?) {
    show { state in
      guard let now = current.value else { return nil }
      state.pickedFrom = tag
      if let tag, state.pickedTo.map({ textEquals($0, tag) }) == true { state.pickedTo = nil }
      return now.selection
    }
  }
  public func pickTo(tag: String) {
    show { state in
      guard let now = current.value else { return nil }
      state.pickedTo = tag
      service.rememberPick(from: now.from, to: tag)
      if state.pickedFrom.map({ textEquals($0, tag) }) == true
        || (state.pickedFrom == nil && textEquals(now.from, tag))
      {
        state.pickedFrom = now.to
      }
      return now.selection
    }
  }
  public func swap() {
    show { state in
      guard let now = current.value, let to = now.to else { return nil }
      state.pickedFrom = to
      state.pickedTo = now.from
      return now.selection
    }
  }
  public func download() {
    guard case .NeedsDownload(let languages) = current.value?.phase else { return }
    for tag in languages { service.download(tag: tag) }
  }
  public func retry() {
    show { state in
      guard let now = current.value else { return nil }
      state.lastRequest = nil
      let failed = service.state.value.failed
      for tag in [now.from, now.to].compactMap({ $0 }) where failed.contains(tag) {
        service.download(tag: tag)
      }
      return now.selection
    }
  }
  /// Select and replace atomically; cancellation and task registration happen outside the lock.
  private func show(_ selection: (inout State) -> ReaderTextSelection?) {
    let next = state.withLock {
      state -> (
        ReaderTextSelection, UUID, Task<Void, any Error>?, TranslationState, (String, String)?
      )? in
      guard let selection = selection(&state) else { return nil }
      let old = state.work
      state.work = nil
      state.generation = UUID()
      let snapshot = service.state.value
      // Main.immediate runs StateFlow's first pass before the action returns in Kotlin.
      let pair = collect(selection: selection, snapshot: snapshot, state: &state)
      return (selection, state.generation, old, snapshot, pair)
    }
    guard let (selection, generation, old, initialSnapshot, initialPair) = next else { return }
    old?.cancel()
    let task = scope.launch { [self] in
      try Task.checkCancellation()
      guard state.withLock({ $0.generation == generation }) else { return }
      if let (from, to) = initialPair {
        try await translate(selection: selection, from: from, to: to, generation: generation)
      }
      // The synchronous pass already consumed this value. Do not replay it after a failure,
      // either: StateFlow would wait for a changed value before retrying its collector.
      var previousSnapshot = initialSnapshot
      for try await snapshot in service.state {
        try Task.checkCancellation()
        guard snapshot != previousSnapshot else { continue }
        previousSnapshot = snapshot
        let pair = state.withLock { state -> (String, String)? in
          guard state.generation == generation else { return nil }
          return collect(selection: selection, snapshot: snapshot, state: &state)
        }
        if let (from, to) = pair {
          try await translate(selection: selection, from: from, to: to, generation: generation)
        }
      }
    }
    let keep = state.withLock {
      guard $0.generation == generation else { return false }
      $0.work = task
      return true
    }
    if !keep { task.cancel() }
  }
  /// Called under the session lock for both the immediate and subsequent collector passes.
  private func collect(
    selection: ReaderTextSelection, snapshot: TranslationState, state: inout State
  ) -> (String, String)? {
    guard snapshot.ready else { return nil }
    let resolved = TranslationLanguages.resolvePair(
      pickedFrom: state.pickedFrom, bookLanguage: service.normalize(selection.bookLanguage),
      preferences: snapshot.preferences, deviceLanguage: snapshot.deviceLanguage)
    let from = resolved.from
    let to = state.pickedTo.flatMap { textEquals($0, from) ? nil : $0 } ?? resolved.to
    let waiting = nextPhase(from: from, to: to, state: snapshot)
    let request = Request(selection: selection, from: from, to: to, provider: snapshot.provider)
    let alreadyDone: Bool
    switch current.value?.phase {
    case .Done, .Translating: alreadyDone = request == state.lastRequest
    default: alreadyDone = false
    }
    if let waiting {
      state.lastRequest = nil
      current.set(
        TextSelectionTranslation(selection: selection, from: from, to: to, phase: waiting))
    } else if !alreadyDone, let to {
      state.lastRequest = request
      current.set(
        TextSelectionTranslation(selection: selection, from: from, to: to, phase: .Translating))
      return (from, to)
    }
    return nil
  }
  private func translate(selection: ReaderTextSelection, from: String, to: String, generation: UUID)
    async throws
  {
    let result = try await runSuspendCatching {
      do {
        return try await service.translateSelection(
          text: trimmed(selection.text), sentence: selection.isShort ? selection.sentence : nil,
          from: from, to: to)
      } catch {
        try Task.checkCancellation()
        throw error
      }
    }
    try Task.checkCancellation()
    let phase: TranslationPhase
    switch result {
    case .success(let result):
      phase = .Done(
        translation: result.translation, sentence: result.sentence, by: result.by,
        fallback: result.fallback)
    case .failure(let error): phase = .Failed(error is DeepLException ? .DeepL : .Translate)
    }
    state.withLock {
      guard $0.generation == generation else { return }
      current.set(TextSelectionTranslation(selection: selection, from: from, to: to, phase: phase))
    }
  }
}
