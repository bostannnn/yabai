import CoreModel
import DataRepository
import Foundation
import Synchronization

/// One lock per destination, shared across repository instances. A delete waits for
/// publication of that file, without waiting behind unrelated network transfers.
package enum RemoteDocumentStorage {
  private struct Entry {
    let lock = AsyncMutex()
    var users = 0
  }
  private static let active = Mutex<[URL: Entry]>([:])

  package static func withLock<T: Sendable>(
    for file: URL, _ operation: @Sendable () async throws -> T
  ) async throws -> T {
    let lock = active.withLock { entries in
      var entry = entries[file] ?? Entry()
      entry.users += 1
      entries[file] = entry
      return entry.lock
    }
    defer {
      active.withLock { entries in
        guard var entry = entries[file] else { return }
        entry.users -= 1
        entries[file] = entry.users > 0 ? entry : nil
      }
    }
    return try await lock.withLock(operation)
  }

  package static func hasContent(_ file: URL) -> Bool {
    guard let attributes = try? FileManager.default.attributesOfItem(atPath: file.path),
      attributes[.type] as? FileAttributeType == .typeRegular,
      let size = attributes[.size] as? NSNumber
    else { return false }
    return size.int64Value > 0
  }

  /// Call under the destination lock. No transfer writes directly to a reader-visible URL.
  package static func store(
    _ file: URL, description: String, download: @Sendable (URL) async throws -> Void
  ) async throws {
    try await writeFileAtomically(destination: file, targetDescription: description) { temporary in
      do {
        try await download(temporary)
      } catch {
        try Task.checkCancellation()
        throw error
      }
      try Task.checkCancellation()
      guard hasContent(temporary) else { throw DownloadError("Unable to save \(description).") }
    }
  }
}
