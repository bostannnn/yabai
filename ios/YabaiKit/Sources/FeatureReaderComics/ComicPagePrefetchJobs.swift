import CoreCommon
import CoreModel
import Foundation
import Synchronization

final class ComicPagePrefetchJobs: Sendable {
  private struct Job { let id: UUID; let task: Task<Void, any Error> }
  private let jobs = Mutex<[ [UInt16]: Job ]>([:])
  private let scope: TaskScope
  init(scope: TaskScope) { self.scope = scope }
  func retarget(targets: [(String, @Sendable () async throws -> Void)], isCached: (String) -> Bool) {
    let keys = Set(targets.map { textKey($0.0) })
    cancelWhere { !keys.contains(textKey($0)) }
    for (key, load) in targets {
      if isCached(key) { continue }
      jobs.withLock { jobs in
        let key = textKey(key)
        if jobs[key] != nil { return }
        let id = UUID()
        let task = scope.launch { [self] in
          self.jobs.withLock { _ in () }
          defer { self.jobs.withLock { if $0[key]?.id == id { $0[key] = nil } } }
          do { try Task.checkCancellation(); try await load() }
          catch { if !Task.isCancelled && !(error is CancellationError) { throw error } }
        }
        jobs[key] = Job(id: id, task: task)
      }
    }
  }
  func cancelWhere(_ predicate: (String) -> Bool) {
    let tasks = jobs.withLock { jobs in
      let keys = jobs.keys.filter { predicate(String(decoding: $0, as: UTF16.self)) || jobs[$0]?.task.isCancelled == true }
      return keys.compactMap { jobs.removeValue(forKey: $0)?.task }
    }
    tasks.forEach { $0.cancel() }
  }
  func cancelAll() { cancelWhere { _ in true } }
}
