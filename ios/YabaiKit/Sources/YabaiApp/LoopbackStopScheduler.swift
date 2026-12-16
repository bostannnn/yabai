#if DEBUG && targetEnvironment(simulator)
import FeatureDownloads

/// Only used by the isolated loopback UI test. The queue writes Canceling before it
/// interrupts the worker. Keep that real transition observable for a screenshot.
struct LoopbackStopScheduler: DownloadWorkScheduler {
  let worker: TaskDownloadWorkScheduler

  func scheduleEntry(entryId: String) { worker.scheduleEntry(entryId: entryId) }
  func cancelEntry(entryId: String) { worker.cancelEntry(entryId: entryId) }

  func interruptEntry(entryId: String, paused: Bool) -> Bool {
    if paused { return worker.interruptEntry(entryId: entryId, paused: true) }
    Task {
      try? await Task.sleep(for: .seconds(8))
      _ = worker.interruptEntry(entryId: entryId, paused: false)
    }
    return true
  }
}
#endif
