import CoreCommon
import CoreModel

@MainActor public final class ReaderActiveSessionTracker {
  private let item: ReadableItem
  private let recorder: any JournalReadingSessionRecorder
  private let scope: TaskScope
  private let nowEpochMillis: @Sendable () -> Int64
  private var startedAtEpochMillis: Int64?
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
    startedAtEpochMillis = nowEpochMillis()
    fromPage = page
    fromPercent = percent
  }
  public func flushAndReset(page: Int?, percent: Double?, pageCount: Int?) {
    guard let startedAt = startedAtEpochMillis else { return }
    let endedAt = nowEpochMillis()
    startedAtEpochMillis = nil
    if endedAt &- startedAt <= 0 { return }
    scope.launch { [self] in
      try Task.checkCancellation()
      // Kotlin reads these mutable fields inside launch, not when scheduling the work.
      let input = await sessionInput(
        startedAt: startedAt, endedAt: endedAt, page: page, percent: percent, pageCount: pageCount)
      try await recorder.recordReadingSession(input: input)
    }
    fromPage = page
    fromPercent = percent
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
