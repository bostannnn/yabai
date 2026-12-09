import CoreModel
import Testing

@testable import FeatureDownloads

struct DownloadsButtonStateTest {
  @Test("nothing queued shows no ring")
  func nothing_queued_shows_no_ring() {
    #expect(DownloadEntriesSnapshot(entries: []).buttonState == DownloadsButtonState())
  }
  @Test("a failure with nothing running shows the dot")
  func a_failure_with_nothing_running_shows_the_dot() {
    #expect(
      DownloadEntriesSnapshot(entries: [entry("a", .Failed, files: 1)]).buttonState
        == DownloadsButtonState(hasFailed: true))
  }
  @Test("the first file of a run downloads without a known fraction")
  func the_first_file_of_a_run_downloads_without_a_known_fraction() {
    #expect(
      DownloadEntriesSnapshot(entries: [entry("a", .Running, files: 1)]).buttonState
        == DownloadsButtonState(activeCount: 1, progress: nil))
  }
  @Test("entries finished during the run keep counting toward it")
  func entries_finished_during_the_run_keep_counting_toward_it() {
    let snapshot = DownloadEntriesSnapshot(entries: [
      entry("old", .Completed, files: 4, done: 4, createdAt: 1, completedAt: 5),
      entry("a", .Completed, files: 1, done: 1, createdAt: 10, completedAt: 20),
      entry("b", .Running, files: 2, done: 1, createdAt: 11),
      entry("c", .Queued, files: 1, createdAt: 12),
    ])
    #expect(snapshot.buttonState == DownloadsButtonState(activeCount: 2, progress: 0.5))
  }
  @Test("a queue waiting for its server keeps its fraction")
  func a_queue_waiting_for_its_server_keeps_its_fraction() {
    #expect(
      DownloadEntriesSnapshot(entries: [entry("a", .PausedConnectivity, files: 1, createdAt: 10)])
        .buttonState == DownloadsButtonState(activeCount: 1, progress: 0))
  }
  private func entry(
    _ id: String, _ status: DownloadEntryStatus, files: Int, done: Int = 0, createdAt: Int64 = 1,
    completedAt: Int64? = nil
  ) -> DownloadEntry {
    let ids = (1...files).map { "\(id)-\($0)" }
    return testEntry(
      id, status: status, items: ids, done: ModelStringSet(ids.prefix(done)), createdAt: createdAt,
      completedAt: completedAt
    ).copy {
      $0.selectedItemId = id
      $0.selectedItemTitle = id
    }
  }
}
