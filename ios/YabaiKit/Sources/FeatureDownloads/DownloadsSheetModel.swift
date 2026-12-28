import CoreModel
import Foundation

internal enum DownloadsSheetSection: String, Hashable, Sendable {
  case Downloading, Waiting, Failed, Finished
  var title: String {
    switch self {
    case .Downloading: "Downloading"
    case .Waiting: "Waiting"
    case .Failed: "Couldn't download"
    case .Finished: "Finished"
    }
  }
}
internal struct DownloadsDayGroup: Hashable, Sendable {
  let label: String
  var entries: [DownloadEntry]
}
extension DownloadEntry {
  internal func sheetSection() -> DownloadsSheetSection {
    switch status {
    case .Running, .Canceling: .Downloading
    case .Queued, .PausedConnectivity: .Waiting
    case .Failed: .Failed
    case .Completed, .Canceled: .Finished
    }
  }
  /// A requested stop still counts as active until the worker finishes, but has no further action.
  internal func rowSection() -> DownloadsSheetSection {
    status == .Canceling ? .Waiting : sheetSection()
  }
  internal var finishedAtEpochMillis: Int64 { completedAtEpochMillis ?? updatedAtEpochMillis }
  internal func fileCountLabel() -> String? { totalItemCount > 1 ? "\(totalItemCount) files" : nil }
  internal func fileProgressLabel() -> String? {
    totalItemCount > 1
      ? "\(min(completedItemCount, totalItemCount)) of \(totalItemCount) files" : nil
  }
  /// The part of the current file that has arrived. A file counts here only until the queue has it as saved.
  internal func runningFraction(_ sample: TransferProgress?) -> Double? {
    guard status == .Running, let sample, sample.item == currentItemId, !completedItemIds.contains(sample.item)
    else { return nil }
    return sample.fraction
  }
  /// The whole batch, each file one part of it. A single file has no fraction until its size is known.
  internal func fileProgressFraction(sample: TransferProgress? = nil) -> Double? {
    let partial = runningFraction(sample)
    guard totalItemCount > 0 else { return nil }
    if totalItemCount == 1, completedItemCount == 0 { return partial }
    return min(1, (Double(completedItemCount) + (partial ?? 0)) / Double(totalItemCount))
  }
  internal func activityLabel() -> String {
    if status == .Canceling { return "Stopping after this file" }
    return nonblank(currentItemTitle).map { "Downloading \($0)" } ?? "Downloading"
  }
  internal func waitingLabel(item: ReadableItem?) -> String {
    if status == .Canceling { return activityLabel() }
    if status == .PausedConnectivity { return "Waiting for \(sourceType.displayName())" }
    return fileCountLabel() ?? downloadItemDetail(item: item) ?? "Waiting"
  }
  internal func failureLabel() -> String {
    let got =
      totalItemCount > 1 && completedItemCount > 0
      ? "Got \(min(completedItemCount, totalItemCount)) of \(totalItemCount) files" : nil
    var reason =
      errorMessage.map(trimmed).flatMap { $0.isEmpty ? nil : $0 } ?? "The download stopped"
    if reason.utf16.last == 46 {
      reason = String(decoding: reason.utf16.dropLast(), as: UTF16.self)
    }
    return [got, reason].compactMap { $0 }.joined(separator: ". ")
  }
  internal func finishedLabel(item: ReadableItem?, nowEpochMillis: Int64, zone: TimeZone = .current)
    -> String
  {
    let what: String?
    if status == .Canceled {
      what =
        totalItemCount > 1 && completedItemCount > 0
        ? "Stopped after \(min(completedItemCount, totalItemCount)) of \(totalItemCount) files"
        : "Stopped"
    } else {
      what = fileCountLabel() ?? downloadItemDetail(item: item)
    }
    return [
      what,
      downloadFinishedTimeLabel(
        epochMillis: finishedAtEpochMillis, nowEpochMillis: nowEpochMillis, zone: zone),
    ].compactMap { $0 }.joined(separator: " · ")
  }
  internal var opensDirectly: Bool { status == .Completed && totalItemCount == 1 }
}
internal func downloadsSheetSummary(snapshot: DownloadEntriesSnapshot) -> String? {
  guard !snapshot.entries.isEmpty else { return nil }
  var counts = ModelOrderedMap<DownloadsSheetSection, Int>()
  for entry in snapshot.entries { counts[entry.sheetSection(), default: 0] += 1 }
  let parts = [
    counts[.Downloading].map { "\($0) downloading" }, counts[.Waiting].map { "\($0) waiting" },
    counts[.Failed].map { "\($0) couldn't download" },
  ].compactMap { $0 }
  return parts.isEmpty ? "Nothing downloading" : parts.joined(separator: " · ")
}
internal func finishedDownloadsByDay(
  entries: [DownloadEntry], nowEpochMillis: Int64, zone: TimeZone = .current
) -> [DownloadsDayGroup] {
  let calendar = downloadsCalendar(zone)
  let today = calendar.startOfDay(for: downloadsDate(nowEpochMillis))
  let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
  var groups = ModelOrderedMap<String, [DownloadEntry]>()
  for entry in entries.filter({ $0.sheetSection() == .Finished }).sorted(by: {
    $0.finishedAtEpochMillis > $1.finishedAtEpochMillis
  }) {
    let date = calendar.startOfDay(for: downloadsDate(entry.finishedAtEpochMillis))
    let label = date == today ? "Today" : date == yesterday ? "Yesterday" : "Earlier"
    groups[label, default: []].append(entry)
  }
  return groups.map { DownloadsDayGroup(label: $0.key, entries: $0.value) }
}
internal func downloadFinishedTimeLabel(
  epochMillis: Int64, nowEpochMillis: Int64, zone: TimeZone = .current
) -> String {
  let calendar = downloadsCalendar(zone)
  let then = downloadsDate(epochMillis)
  let today = calendar.startOfDay(for: downloadsDate(nowEpochMillis))
  if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
    calendar.startOfDay(for: then) >= yesterday
  {
    let formatter = DateFormatter()
    formatter.calendar = calendar
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = zone
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: then)
  }
  return shortDayLabel(day: then, today: today, zone: zone)
}
internal func downloadItemDetail(item: ReadableItem?) -> String? {
  guard let item, let detail = nonblank(item.librarySecondaryText()),
    !textEquals(detail, item.libraryPrimaryText()), !textEquals(detail, item.title)
  else { return nil }
  return detail
}
private func downloadsDate(_ millis: Int64) -> Date {
  Date(timeIntervalSince1970: Double(millis) / 1000)
}
private func downloadsCalendar(_ zone: TimeZone) -> Calendar {
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  return calendar
}
