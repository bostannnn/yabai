import CoreModel

public extension Optional where Wrapped == ItemProgressSummary {
  func readingStatus() -> LibraryReadingStatus {
    guard let progress = self, !progress.isJustStarted else { return .NOT_STARTED }
    return progress.isComplete ? .FINISHED : .IN_PROGRESS
  }
}

public func seriesReadingStatus(_ issues: [ItemProgressSummary?]) -> LibraryReadingStatus {
  let statuses = issues.map { $0.readingStatus() }
  if statuses.allSatisfy({ $0 == .FINISHED }) { return .FINISHED }
  if statuses.allSatisfy({ $0 == .NOT_STARTED }) { return .NOT_STARTED }
  return .IN_PROGRESS
}

extension ItemProgressSummary {
  internal var isComplete: Bool { isFinished || fraction >= 0.999 }
  internal var hasStarted: Bool { fraction > 0 }
}
