import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore

@MainActor struct AppRemoteArtifactAutoFlushPolicyTest {
  private let item = pendingComic
  private let key = AppRemoteArtifactAutoFlushKey(
    artifact: .PROGRESS, itemId: pendingComic.id, updatedAtEpochMillis: 100)
  private let failures = [SourceProgressSyncFailure(
    sourceType: .KAVITA, throwable: PendingError("No route"))]
  private let clock = PendingClock()
  private let policy: AppRemoteArtifactAutoFlushPolicy
  init() { policy = .init(currentTimeMillis: clock.now) }

  private func eligible(_ key: AppRemoteArtifactAutoFlushKey) -> [ReadableItem] {
    policy.eligibleItemsForAutomaticFlush(pendingKeys: [key], remoteItems: [item])
  }

  @Test("unchanged successful fingerprint is deduped after throttle window")
  func unchangedSuccessfulFingerprintIsDedupedAfterThrottleWindow() {
    #expect(eligible(key) == [item])
    policy.recordAutomaticFlushAttempt(pendingKeys: [key], attemptedItems: [item], failures: [])
    clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS)
    #expect(eligible(key).isEmpty)
  }

  @Test("changed fingerprint waits for duplicate throttle")
  func changedFingerprintWaitsForDuplicateThrottle() {
    let changed = AppRemoteArtifactAutoFlushKey(
      artifact: .PROGRESS, itemId: item.id, updatedAtEpochMillis: 200)
    policy.recordAutomaticFlushAttempt(pendingKeys: [key], attemptedItems: [item], failures: [])
    clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS - 1)
    #expect(eligible(changed).isEmpty)
    clock.advance(1)
    #expect(eligible(changed) == [item])
  }

  @Test("failed fingerprint waits for failure backoff")
  func failedFingerprintWaitsForFailureBackoff() {
    policy.recordAutomaticFlushAttempt(pendingKeys: [key], attemptedItems: [item], failures: failures)
    clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS)
    #expect(eligible(key).isEmpty)
    clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_FAILURE_BACKOFF_MILLIS - AUTO_REMOTE_ARTIFACT_FLUSH_THROTTLE_MILLIS)
    #expect(eligible(key) == [item])
  }

  @Test("external failed attempt backs off later automatic flush")
  func externalFailedAttemptBacksOffLaterAutomaticFlush() {
    policy.recordExternalFlushAttempt(pendingKeys: [key], attemptedItems: [item], failures: failures)
    clock.advance(AUTO_REMOTE_ARTIFACT_FLUSH_FAILURE_BACKOFF_MILLIS - 1)
    #expect(eligible(key).isEmpty)
    clock.advance(1)
    #expect(eligible(key) == [item])
  }
}
