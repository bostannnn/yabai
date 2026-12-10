public func journalYearMonthColumns(compact: Bool) -> Int { compact ? 3 : 4 }

public func formatJournalCellMinutes(_ millis: Int64) -> String {
  let minutes = max(1, (millis &+ 59_999) / 60_000)
  if minutes < 60 { return "\(minutes)m" }
  let rest = minutes % 60
  if rest == 0 || minutes >= 600 { return "\(minutes / 60)h" }
  let paddedRest = rest < 10 ? "0\(rest)" : "\(rest)"
  return "\(minutes / 60)h \(paddedRest)"
}
