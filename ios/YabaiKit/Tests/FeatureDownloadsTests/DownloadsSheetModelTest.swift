import CoreModel
import Foundation
import Testing

@testable import FeatureDownloads

struct DownloadsSheetModelTest {
  @Test func byteProgressWithAndWithoutLength() {
    #expect(TransferProgress(item: "one", received: 5, total: 20).fraction == 0.25)
    #expect(TransferProgress(item: "one", received: 5, total: nil).fraction == nil)
    #expect(TransferProgress(item: "one", received: 5, total: 0).fraction == nil)
  }
  let zone = TimeZone.gmt
  var now: Int64 { at(2026, 10, 23, 15, 0) }
  @Test("the summary counts what runs, waits and failed")
  func the_summary_counts_what_runs_waits_and_failed() {
    let snapshot = DownloadEntriesSnapshot(entries: [
      entry("a", .Running), entry("b", .Queued), entry("c", .PausedConnectivity),
      entry("d", .Failed), entry("e", .Completed),
    ])
    #expect(
      downloadsSheetSummary(snapshot: snapshot) == "1 downloading · 2 waiting · 1 couldn't download"
    )
  }
  @Test("only finished downloads say nothing is downloading, and an empty sheet has no summary")
  func only_finished_downloads_say_nothing_is_downloading_and_an_empty_sheet_has_no_summary() {
    #expect(
      downloadsSheetSummary(snapshot: DownloadEntriesSnapshot(entries: [entry("a", .Completed)]))
        == "Nothing downloading")
    #expect(downloadsSheetSummary(snapshot: DownloadEntriesSnapshot(entries: [])) == nil)
  }
  @Test("stopping counts as downloading and a stopped download as finished")
  func stopping_counts_as_downloading_and_a_stopped_download_as_finished() {
    #expect(entry("a", .Canceling).sheetSection() == .Downloading)
    #expect(entry("a", .Canceled).sheetSection() == .Finished)
  }
  @Test("finished downloads group by day, newest first")
  func finished_downloads_group_by_day_newest_first() {
    let entries = [
      entry("old", .Completed, finishedAt: at(2026, 10, 12, 9, 0)),
      entry("today-early", .Completed, finishedAt: at(2026, 10, 23, 9, 15)),
      entry("yesterday", .Canceled, finishedAt: at(2026, 10, 22, 21, 3)),
      entry("today-late", .Completed, finishedAt: at(2026, 10, 23, 10, 42)),
      entry("running", .Running),
    ]
    let days = finishedDownloadsByDay(entries: entries, nowEpochMillis: now, zone: zone)
    #expect(days.map(\.label) == ["Today", "Yesterday", "Earlier"])
    #expect(days.first?.entries.map(\.id) == ["today-late", "today-early"])
    #expect(days.last?.entries.map(\.id) == ["old"])
  }
  @Test("times read as a clock for two days, then as a date")
  func times_read_as_a_clock_for_two_days_then_as_a_date() {
    #expect(
      downloadFinishedTimeLabel(
        epochMillis: at(2026, 10, 23, 10, 42), nowEpochMillis: now, zone: zone) == "10:42")
    #expect(
      downloadFinishedTimeLabel(
        epochMillis: at(2026, 10, 22, 21, 3), nowEpochMillis: now, zone: zone) == "21:03")
    #expect(
      downloadFinishedTimeLabel(
        epochMillis: at(2026, 10, 18, 8, 0), nowEpochMillis: now, zone: zone) == "18 Oct")
    #expect(
      downloadFinishedTimeLabel(
        epochMillis: at(2025, 12, 30, 8, 0), nowEpochMillis: now, zone: zone) == "30 Dec 2025")
  }
  @Test("several files count by file, one file has no count")
  func several_files_count_by_file_one_file_has_no_count() {
    let several = entry("a", .Running, files: 24, done: 12)
    let one = entry("b", .Running)
    #expect(several.fileProgressLabel() == "12 of 24 files")
    #expect(several.fileProgressFraction() == 0.5)
    #expect(one.fileProgressLabel() == nil)
    #expect(one.fileProgressFraction() == nil)
  }
  @Test("the ring counts the whole batch, with the part of the file on its way")
  func the_ring_counts_the_whole_batch_with_the_part_of_the_file_on_its_way() {
    let batch = entry("a", .Running, files: 4, done: 1).copy { $0.currentItemId = $0.actionItems[1].id }
    let current = batch.actionItems[1].id
    let half = TransferProgress(item: current, received: 50, total: 100)
    #expect(batch.fileProgressFraction(sample: half) == 0.375)
    // Its size is not known, or the sample is of another file: only the finished files count.
    #expect(batch.fileProgressFraction(sample: .init(item: current, received: 50, total: nil)) == 0.25)
    #expect(batch.fileProgressFraction(sample: .init(item: "old", received: 50, total: 100)) == 0.25)
    // The file is saved while its last sample is still there: it counts once.
    let saved = batch.copy { $0.completedItemIds = ModelStringSet($0.actionItems.prefix(2).map(\.id)) }
    #expect(saved.fileProgressFraction(sample: .init(item: current, received: 100, total: 100)) == 0.5)
    #expect(batch.copy { $0.status = .Queued }.fileProgressFraction(sample: half) == 0.25)
    let one = entry("b", .Running).copy { $0.currentItemId = $0.actionItems[0].id }
    let file = one.actionItems[0].id
    #expect(one.fileProgressFraction(sample: .init(item: file, received: 50, total: 100)) == 0.5)
    #expect(one.fileProgressFraction(sample: .init(item: file, received: 50, total: nil)) == nil)
  }
  @Test("the running line names the file, or says it is stopping")
  func the_running_line_names_the_file_or_says_it_is_stopping() {
    #expect(
      entry("a", .Running).copy { $0.currentItemTitle = "Neon Ronin #13" }.activityLabel()
        == "Downloading Neon Ronin #13")
    #expect(entry("a", .Running).activityLabel() == "Downloading")
    #expect(entry("a", .Canceling).activityLabel() == "Stopping after this file")
  }
  @Test("a download held for its server says which")
  func a_download_held_for_its_server_says_which() {
    #expect(entry("a", .PausedConnectivity).waitingLabel(item: nil) == "Waiting for Kavita")
    #expect(entry("a", .Queued, files: 8).waitingLabel(item: nil) == "8 files")
  }
  @Test("a failure says how far it got and what went wrong")
  func a_failure_says_how_far_it_got_and_what_went_wrong() {
    #expect(
      entry("a", .Failed, files: 4, done: 2).copy { $0.errorMessage = "HTTP 500." }.failureLabel()
        == "Got 2 of 4 files. HTTP 500")
    #expect(entry("b", .Failed).failureLabel() == "The download stopped")
  }
  @Test("a finished row says what it is and when, a stopped one how far it got")
  func a_finished_row_says_what_it_is_and_when_a_stopped_one_how_far_it_got() {
    let done = entry("a", .Completed, files: 3, done: 3, finishedAt: at(2026, 10, 23, 10, 42))
    let stopped = entry("b", .Canceled, files: 24, done: 6, finishedAt: at(2026, 10, 18, 8, 0))
    #expect(done.finishedLabel(item: nil, nowEpochMillis: now, zone: zone) == "3 files · 10:42")
    #expect(
      stopped.finishedLabel(item: nil, nowEpochMillis: now, zone: zone)
        == "Stopped after 6 of 24 files · 18 Oct")
  }
  @Test("several files show their count, one book its own line")
  func several_files_show_their_count_one_book_its_own_line() {
    let book = ReadableItem(
      id: "a", sourceType: .KAVITA, libraryId: "library", title: "The Salt Orchard", format: .EPUB,
      bookMetadata: BookMetadata(author: "Mira Kalden"))
    let one = entry("a", .Completed, done: 1, finishedAt: at(2026, 10, 23, 9, 15))
    let several = entry("b", .Completed, files: 3, done: 3, finishedAt: at(2026, 10, 23, 9, 15))
    #expect(one.finishedLabel(item: book, nowEpochMillis: now, zone: zone) == "Mira Kalden · 09:15")
    #expect(several.finishedLabel(item: book, nowEpochMillis: now, zone: zone) == "3 files · 09:15")
    #expect(entry("c", .Queued, files: 3).waitingLabel(item: book) == "3 files")
  }
  @Test("only a finished single book opens straight away")
  func only_a_finished_single_book_opens_straight_away() {
    #expect(entry("a", .Completed, done: 1).opensDirectly)
    #expect(!entry("b", .Completed, files: 3, done: 3).opensDirectly)
    #expect(!entry("c", .Canceled).opensDirectly)
  }
  private func entry(
    _ id: String, _ status: DownloadEntryStatus, files: Int = 1, done: Int = 0,
    finishedAt: Int64? = nil
  ) -> DownloadEntry {
    let finish = finishedAt ?? now
    let items = (1...files).map { testQueuedItem("\(id)-\($0)", title: "\(id) \($0)") }
    return DownloadEntry(
      id: id, selectedItemId: id, selectedItemTitle: id, sourceType: .KAVITA,
      actionItems: items, trackedItemIds: ModelStringSet(items.map(\.id)),
      completedItemIds: ModelStringSet(items.prefix(done).map(\.id)),
      status: status, createdAtEpochMillis: finish, updatedAtEpochMillis: finish,
      completedAtEpochMillis: status == .Completed ? finish : nil)
  }
}
func at(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, zone: TimeZone = .gmt)
  -> Int64
{
  var calendar = Calendar(identifier: .gregorian)
  calendar.timeZone = zone
  return Int64(
    calendar.date(
      from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
      .timeIntervalSince1970 * 1000)
}
