import CoreCommon
import CoreModel
import DataRepository
import Foundation
import Synchronization

/// Only retain failed row identities. A retry resolves the current value (including a
/// deletion) under the same writer lock as a normal save, never a captured snapshot.
final class ReaderWriteRecovery: Sendable {
  enum Table: Sendable { case progress, session }
  private struct Failures {
    var progress = ModelStringSet()
    var session = ModelStringSet()
    var isEmpty: Bool { progress.isEmpty && session.isEmpty }
  }

  private let failures = Mutex(Failures())
  private let progressLock = AsyncMutex()
  private let sessionLock = AsyncMutex()
  let notice = CurrentValueFlow<UUID?>(nil)

  private func record(_ table: Table, _ id: String, failed: Bool, retry: Bool) {
    failures.withLock { state in
      let wasEmpty = state.isEmpty
      if !failed && wasEmpty { return }
      switch table {
      case .progress:
        if failed { state.progress.insert(id) } else { state.progress.remove(id) }
      case .session:
        if failed { state.session.insert(id) } else { state.session.remove(id) }
      }
      if state.isEmpty { notice.set(nil) }
      else if failed && (wasEmpty || retry) { notice.set(UUID()) }
    }
  }

  func write(
    _ table: Table, id: String, startup: any AppStartupTasks, retry: Bool,
    persist: @Sendable () async throws -> Void
  ) async throws {
    // Startup can itself wait on reader work. Never hold the write lock across it.
    do { try await startup.initialize() }
    catch {
      if !isCancellation(error) { record(table, id, failed: true, retry: retry) }
      throw error
    }
    let lock = table == .progress ? progressLock : sessionLock
    try await lock.withLock { [self] in
      if retry && !failures.withLock({ state in
        table == .progress ? state.progress.contains(id) : state.session.contains(id)
      }) { return }
      do {
        try await persist()
        record(table, id, failed: false, retry: retry)
      } catch {
        if !isCancellation(error) { record(table, id, failed: true, retry: retry) }
        throw error
      }
    }
  }

  /// A bad row must neither starve other books nor spin forever on a full disk.
  func retryFailed(_ retry: (Table, String) async throws -> Void) async throws {
    let pending = failures.withLock { $0 }
    var firstError: (any Error)?
    for (table, ids) in [(Table.progress, pending.progress), (.session, pending.session)] {
      for id in ids {
        try Task.checkCancellation()
        do { try await retry(table, id) }
        catch {
          if isCancellation(error) { throw error }
          if firstError == nil { firstError = error }
        }
      }
    }
    if let firstError { throw firstError }
  }
}
