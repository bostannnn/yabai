import CoreModel
import DataRepository
import Foundation
import Testing

struct RemoteSourceConnectivityPolicyTest {
  @Test("remote work gates by operation type and reachability")
  func remoteWorkGatesByOperationTypeAndReachability() {
    let policy = RemoteSourceConnectivityPolicy()
    #expect(policy.reachabilityFor(.KAVITA) == .Unknown)
    #expect(policy.canOpenRemoteItem(.KAVITA))
    #expect(policy.canAttemptReaderContent(.KAVITA))
    #expect(!policy.canFetchCover(.KAVITA))
    #expect(!policy.canScheduleDownload(.KAVITA))
    #expect(!policy.canAttemptProgressSync(.KAVITA))
    policy.markChecking(.KAVITA)
    assertBlocked(policy)
    policy.markUnavailable(.KAVITA)
    assertBlocked(policy)
    policy.markReachable(.KAVITA)
    #expect(policy.canOpenRemoteItem(.KAVITA))
    #expect(policy.canAttemptReaderContent(.KAVITA))
    #expect(policy.canFetchCover(.KAVITA))
    #expect(policy.canScheduleDownload(.KAVITA))
    #expect(policy.canAttemptProgressSync(.KAVITA))
    #expect(!policy.canOpenRemoteItem(.LOCAL))
    #expect(!policy.canAttemptReaderContent(.LOCAL))
    #expect(!policy.canAttemptProgressSync(.LOCAL))
  }
  private func assertBlocked(_ policy: RemoteSourceConnectivityPolicy) {
    #expect(!policy.canOpenRemoteItem(.KAVITA))
    #expect(!policy.canAttemptReaderContent(.KAVITA))
    #expect(!policy.canFetchCover(.KAVITA))
    #expect(!policy.canScheduleDownload(.KAVITA))
    #expect(!policy.canAttemptProgressSync(.KAVITA))
  }
  @Test("explicit probes are allowed for remote sources")
  func explicitProbesAreAllowedForRemoteSources() {
    let policy = RemoteSourceConnectivityPolicy()
    #expect(policy.canRunExplicitProbe(.KAVITA))
    #expect(!policy.canRunExplicitProbe(.LOCAL))
  }
  @Test(arguments: SourceType.allCases, SourceConnectivityState.allCases)
  func everyGateTruthTable(source: SourceType, state: SourceConnectivityState) {
    let policy = RemoteSourceConnectivityPolicy()
    switch state {
    case .Unknown: policy.clear(source)
    case .Checking: policy.markChecking(source)
    case .Offline: policy.markUnavailable(source)
    case .Online: policy.markReachable(source)
    }
    let online = state == .Online
    let reader = source != .LOCAL && (online || state == .Unknown)
    let progress = source != .LOCAL && online
    #expect(policy.reachabilityFor(source) == state)
    #expect(policy.isReachable(source) == online)
    #expect(policy.isUnavailable(source) == (state == .Offline))
    #expect(policy.canAttemptReaderContent(source) == reader)
    #expect(policy.canOpenRemoteItem(source) == reader)
    #expect(policy.canAttemptRemoteOpen(source) == reader)
    #expect(policy.canFetchCover(source) == online)
    #expect(policy.canScheduleDownload(source) == online)
    #expect(policy.canRunExplicitProbe(source) == (source != .LOCAL))
    #expect(policy.canAttemptDownloadedProgressSync(source) == progress)
    #expect(policy.canFlushDownloadedStartupProgress(source) == progress)
    #expect(policy.canAttemptProgressSync(source) == progress)
    #expect(policy.canFlushStartupProgress(source, hasStoredDocument: true) == progress)
    #expect(policy.canFlushStartupProgress(source, hasStoredDocument: false) == progress)
    policy.clear(source)
    #expect(policy.reachabilityFor(source) == .Unknown)
  }
  @Test func failureRecordingSyncAggregationAndSourceIsolation() {
    let policy = RemoteSourceConnectivityPolicy()
    policy.recordReaderContentFailure(.KAVITA, throwable: URLError(.timedOut))
    #expect(policy.isUnavailable(.KAVITA))
    policy.recordReaderContentSuccess(.KAVITA)
    #expect(policy.isReachable(.KAVITA))
    policy.recordProgressSyncFailure(.KAVITA, throwable: URLError(.cannotConnectToHost))
    #expect(policy.isUnavailable(.KAVITA))
    policy.recordProgressSyncSuccess(.KAVITA)
    #expect(policy.isReachable(.KAVITA))
    policy.markFromFailure(.GRIMMORY, throwable: Unauthorized())
    #expect(policy.isReachable(.GRIMMORY))
    policy.markFromSyncFailures(attemptedSourceTypes: [.KAVITA, .GRIMMORY], failures: [
      SourceProgressSyncFailure(sourceType: .KAVITA, throwable: Unauthorized()),
      SourceProgressSyncFailure(sourceType: .KAVITA, throwable: URLError(.timedOut)),
      SourceProgressSyncFailure(sourceType: .GRIMMORY, throwable: Unauthorized()),
    ])
    #expect(policy.isUnavailable(.KAVITA))
    #expect(policy.isReachable(.GRIMMORY))
    policy.markChecking(.GRIMMORY)
    policy.markFromSyncFailures(attemptedSourceTypes: [.KAVITA], failures: [
      SourceProgressSyncFailure(sourceType: .GRIMMORY, throwable: URLError(.timedOut)),
    ])
    #expect(policy.reachabilityFor(.GRIMMORY) == .Checking)
    policy.markFromSyncFailures(attemptedSourceTypes: [.KAVITA], failures: [])
    #expect(policy.isReachable(.KAVITA))
    policy.markFromFailure(.GRIMMORY, throwable: CancellationError())
    #expect(policy.isReachable(.GRIMMORY)) // Kotlin records non-network errors as reachable.
    #expect(policy.reachabilityFlow.value.keys == [.KAVITA, .GRIMMORY])
  }
  @Test func reachabilityUpdatesAreDistinct() async throws {
    let policy = RemoteSourceConnectivityPolicy()
    var iterator = policy.reachabilityFlow.makeAsyncIterator()
    #expect(try await iterator.next()?.isEmpty == true)
    policy.markChecking(.KAVITA)
    #expect(try await iterator.next()?[.KAVITA] == .Checking)
    policy.markChecking(.KAVITA)
    policy.markReachable(.KAVITA)
    #expect(try await iterator.next()?[.KAVITA] == .Online)
    policy.markReachable(.KAVITA)
    policy.markUnavailable(.KAVITA)
    #expect(try await iterator.next()?[.KAVITA] == .Offline)
    policy.markUnavailable(.KAVITA)
    policy.clear(.KAVITA)
    #expect(try await iterator.next()?.isEmpty == true)
  }
  @Test func unavailableMessageUsesSourceDisplayName() {
    for source in SourceType.allCases {
      #expect(RemoteSourceUnavailableException(sourceType: source).localizedDescription ==
        "\(source.displayName()) local network cannot be accessed. Only downloaded or cached items can be opened.")
    }
  }
}
