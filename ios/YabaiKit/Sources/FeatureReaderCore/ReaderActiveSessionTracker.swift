import CoreCommon
import CoreModel

@MainActor public final class ReaderActiveSessionTracker {
  private let item: ReadableItem
  private let recorder: any JournalReadingSessionRecorder
  private let scope: TaskScope
  private let nowEpochMillis: @Sendable () -> Int64
  private var startedAtEpochMillis: Int64?
  private var sessionIsCurrent: (@Sendable () -> Bool)?
  private var fromPage: Int?
  private var fromPercent: Double?
  public init(
    item: ReadableItem, recorder: any JournalReadingSessionRecorder, scope: TaskScope,
    nowEpochMillis: @escaping @Sendable () -> Int64 = { currentEpochMillis() }
  ) {
    self.item = item
    self.recorder = recorder
    self.scope = scope
    self.nowEpochMillis = nowEpochMillis
  }
  public func start(page: Int?, percent: Double?) {
    if startedAtEpochMillis != nil { return }
    sessionIsCurrent = (recorder as? any JournalWriteOrdering)?.trackJournalSession(itemId: item.id)
    startedAtEpochMillis = nowEpochMillis()
    fromPage = page
    fromPercent = percent
  }
  public func flushAndReset(page: Int?, percent: Double?, pageCount: Int?) {
    guard let startedAt = startedAtEpochMillis else { return }
    let endedAt = nowEpochMillis()
    startedAtEpochMillis = nil
    let isCurrent = sessionIsCurrent
    sessionIsCurrent = nil
    if endedAt &- startedAt <= 0 { return }
    let input = sessionInput(
      startedAt: startedAt, endedAt: endedAt, page: page, percent: percent, pageCount: pageCount)
    let write: @Sendable () async throws -> Void = { [recorder] in
      try Task.checkCancellation()
      guard isCurrent?() != false else { return }
      try await recorder.recordReadingSession(input: input)
    }
    scope.launch((recorder as? any JournalWriteOrdering)?
      .orderedJournalWrite(itemId: item.id, operation: write) ?? write)
  }
  private func sessionInput(
    startedAt: Int64, endedAt: Int64, page: Int?, percent: Double?, pageCount: Int?
  ) -> JournalReadingSessionInput {
    .init(
      item: item, startedAtEpochMillis: startedAt, endedAtEpochMillis: endedAt, fromPage: fromPage,
      toPage: page, pageCount: pageCount ?? item.pageCount, fromPercent: fromPercent,
      toPercent: percent)
  }
}
public enum ReaderLeave: String, Hashable, Sendable { case Close, Stop, Dispose }
