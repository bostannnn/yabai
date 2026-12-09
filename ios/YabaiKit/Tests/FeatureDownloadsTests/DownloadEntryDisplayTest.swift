import CoreModel
import Testing

@testable import FeatureDownloads

struct DownloadEntryDisplayTest {
  @Test("completed batch prefers selected item over last current item")
  func completed_batch_prefers_selected_item_over_last_current_item() throws {
    let (entry, items) = fixture(.Completed, done: ["issue-1", "issue-2"])
    #expect(try entry.displayItemForDownloads { id in items.first { $0.id == id } } == items[0])
  }
  @Test("running batch keeps showing current item")
  func running_batch_keeps_showing_current_item() throws {
    let (entry, items) = fixture(.Running, done: ["issue-1"])
    #expect(try entry.displayItemForDownloads { id in items.first { $0.id == id } } == items[2])
  }
  private func fixture(_ status: DownloadEntryStatus, done: ModelStringSet) -> (
    DownloadEntry, [ReadableItem]
  ) {
    let items = [
      testReadableItem("series-1", title: "Series"), testReadableItem("issue-1", title: "Issue 1"),
      testReadableItem("issue-2", title: "Issue 2"),
    ]
    let entry = testEntry(status: status, items: ["issue-1", "issue-2"], done: done).copy {
      $0.selectedItemId = "series-1"
      $0.selectedItemTitle = "Series"
      $0.trackedItemIds = ["series-1", "issue-1", "issue-2"]
      $0.actionItems = [
        testQueuedItem("issue-1", title: "Issue 1"), testQueuedItem("issue-2", title: "Issue 2"),
      ]
      $0.currentItemId = "issue-2"
      $0.currentItemTitle = "Issue 2"
      $0.updatedAtEpochMillis = 2
      $0.completedAtEpochMillis = status == .Completed ? 3 : nil
    }
    return (entry, items)
  }
}
