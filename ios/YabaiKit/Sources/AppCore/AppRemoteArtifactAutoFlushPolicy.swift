import CoreModel
import DataRepository
import FeatureReaderCore
import Synchronization

let AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS: Int64 = 15_000
let AUTO_REMOTE_ARTIFACT_FLUSH_FAILURE_BACKOFF_MILLIS: Int64 = 60_000

public struct AppRemoteArtifactAutoFlushKey: Hashable, Sendable {
  public let artifact: RemoteSyncArtifact
  public let itemId: String
  public let updatedAtEpochMillis: Int64?
  public let fingerprintPart: String

  public init(artifact: RemoteSyncArtifact, itemId: String, updatedAtEpochMillis: Int64?) {
    self.artifact = artifact
    self.itemId = itemId
    self.updatedAtEpochMillis = updatedAtEpochMillis
    fingerprintPart = "\(artifact.rawValue):\(itemId):\(updatedAtEpochMillis ?? 0)"
  }

  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.artifact == rhs.artifact && textEquals(lhs.itemId, rhs.itemId)
      && lhs.updatedAtEpochMillis == rhs.updatedAtEpochMillis
  }
}

public func pendingRemoteArtifactAutoFlushKeys(
  progressByItemId: ModelStringMap<ReaderProgressSnapshot>, journalSnapshot: JournalSnapshot
) -> [AppRemoteArtifactAutoFlushKey] {
  // Startup does not sort progress by ID before distinct and the stable fingerprint sort.
  let progress = progressByItemId.values.filter { $0.isPendingRemoteSync() }.map(\.pendingKey)
  return (progress + pendingJournalKeys(journalSnapshot)).toAutoFlushKeys()
    .sorted { textLess($0.fingerprintPart, $1.fingerprintPart) }
}

struct SourceAutoFlushFingerprint: Hashable, Sendable {
  let parts: [[UInt16]]
}

private struct SourceAutoFlushAttempt: Hashable, Sendable {
  let fingerprint: SourceAutoFlushFingerprint
  let nextAllowedAtEpochMillis: Int64
  let failed: Bool

  func canAttemptSource(_ next: SourceAutoFlushFingerprint, nowEpochMillis: Int64) -> Bool {
    nowEpochMillis >= nextAllowedAtEpochMillis && (failed || fingerprint != next)
  }
}

/// One instance shared by startup, automatic and explicit uploads.
public final class AppRemoteArtifactAutoFlushPolicy: Sendable {
  private let currentTimeMillis: @Sendable () -> Int64
  private let attemptsBySource = Mutex(ModelOrderedMap<SourceType, SourceAutoFlushAttempt>())

  public init(currentTimeMillis: @escaping @Sendable () -> Int64 = { currentEpochMillis() }) {
    self.currentTimeMillis = currentTimeMillis
  }

  public func eligibleItemsForAutomaticFlush(
    pendingKeys: [AppRemoteArtifactAutoFlushKey], remoteItems: [ReadableItem]
  ) -> [ReadableItem] {
    automaticFlushPlan(pendingKeys: pendingKeys, remoteItems: remoteItems).eligible
  }

  /// A later edit or reconnect may be the last event for a book. Wake the
  /// observer once the throttle permits that work, even if no more edits arrive.
  func automaticFlushPlan(
    pendingKeys: [AppRemoteArtifactAutoFlushKey], remoteItems: [ReadableItem]
  ) -> (eligible: [ReadableItem], delay: Int64?) {
    guard !pendingKeys.isEmpty, !remoteItems.isEmpty else { return ([], nil) }
    return attemptsBySource.withLock { attempts in
      let now = currentTimeMillis()
      let fingerprints = fingerprintsBySource(pendingKeys: pendingKeys, remoteItems: remoteItems)
      var eligible = ModelOrderedSet<SourceType>()
      var delay: Int64?
      for (source, fingerprint) in fingerprints {
        if let attempt = attempts[source], !attempt.canAttemptSource(fingerprint, nowEpochMillis: now) {
          if attempt.failed || attempt.fingerprint != fingerprint {
            let remaining = attempt.nextAllowedAtEpochMillis &- now
            delay = min(delay ?? remaining, remaining)
          }
        } else {
          eligible.insert(source)
        }
      }
      return (remoteItems.filter { eligible.contains($0.sourceType) }, delay)
    }
  }

  public func recordAutomaticFlushAttempt(
    pendingKeys: [AppRemoteArtifactAutoFlushKey], attemptedItems: [ReadableItem],
    failures: [SourceProgressSyncFailure]
  ) {
    recordAttempt(pendingKeys, attemptedItems, failures)
  }

  public func recordExternalFlushAttempt(
    pendingKeys: [AppRemoteArtifactAutoFlushKey], attemptedItems: [ReadableItem],
    failures: [SourceProgressSyncFailure]
  ) {
    recordAttempt(pendingKeys, attemptedItems, failures)
  }

  private func recordAttempt(
    _ keys: [AppRemoteArtifactAutoFlushKey], _ items: [ReadableItem],
    _ failures: [SourceProgressSyncFailure]
  ) {
    guard !keys.isEmpty, !items.isEmpty else { return }
    attemptsBySource.withLock { attempts in
      let now = currentTimeMillis()
      let failedSources = ModelOrderedSet(failures.lazy.map(\.sourceType))
      for (source, fingerprint) in fingerprintsBySource(pendingKeys: keys, remoteItems: items) {
        let failed = failedSources.contains(source)
        let delay = failed ? AUTO_REMOTE_ARTIFACT_FLUSH_FAILURE_BACKOFF_MILLIS
          : AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS
        attempts[source] = .init(
          fingerprint: fingerprint, nextAllowedAtEpochMillis: now &+ delay, failed: failed)
      }
    }
  }

  func fingerprintsBySource(
    pendingKeys: [AppRemoteArtifactAutoFlushKey], remoteItems: [ReadableItem]
  ) -> ModelOrderedMap<SourceType, SourceAutoFlushFingerprint> {
    let keys = Dictionary(grouping: pendingKeys) { textKey($0.itemId) }
    var sources = ModelOrderedSet<SourceType>()
    var parts: [SourceType: ModelStringSet] = [:]
    for item in remoteItems {
      for key in keys[textKey(item.id)] ?? [] {
        sources.insert(item.sourceType)
        parts[item.sourceType, default: []].insert(key.fingerprintPart)
      }
    }
    return ModelOrderedMap(sources.map { source in
      let sorted = parts[source, default: []].sorted(by: textLess)
      return (source, SourceAutoFlushFingerprint(parts: sorted.map(textKey)))
    })
  }
}
