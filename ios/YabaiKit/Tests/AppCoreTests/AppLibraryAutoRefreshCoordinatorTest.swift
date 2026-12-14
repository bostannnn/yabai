import AppCore
import CoreModel
import FeatureSettings
import Testing

@MainActor final class AppLibraryAutoRefreshCoordinatorTest {
  private let minute: Int64 = 60000
  private var now: Int64 = 36_000_000
  private var syncedAt = ModelOrderedMap<SourceType, Int64>()
  private var refreshes = 0
  private lazy var coordinator = AppLibraryAutoRefreshCoordinator(
    lastSyncedAt: { [unowned self] in self.syncedAt[$0] },
    nowEpochMillis: { [unowned self] in self.now })
  private func show(_ state: AppUiState) {
    coordinator.refreshIfDue(state: state) { refreshes += 1 }
  }
  private func connected(_ source: SourceType) -> AppUiState {
    AppUiState(selectedSource: source).withConnection(
      source, .init(source: source, hasStoredSession: true))
  }
  @Test("refreshes once the server last synced 15 minutes ago or more")
  func refreshesOnceTheServerLastSynced15MinutesAgoOrMore() {
    syncedAt[.GRIMMORY] = now - 14 * minute
    show(connected(.GRIMMORY))
    #expect(refreshes == 0)
    now += 2 * minute
    show(connected(.GRIMMORY))
    #expect(refreshes == 1)
  }
  @Test("a library never synced here refreshes, and not again until the interval passed")
  func aLibraryNeverSyncedHereRefreshesAndNotAgainUntilTheIntervalPassed() {
    show(connected(.KAVITA))
    show(connected(.KAVITA))
    #expect(refreshes == 1)
    now += 10 * minute
    show(connected(.KAVITA))
    #expect(refreshes == 1)
    now += 6 * minute
    show(connected(.KAVITA))
    #expect(refreshes == 2)
  }
  @Test("a sync after the try restarts the wait") func aSyncAfterTheTryRestartsTheWait() {
    show(connected(.GRIMMORY))
    now += 20 * minute
    syncedAt[.GRIMMORY] = now - minute
    show(connected(.GRIMMORY))
    #expect(refreshes == 1)
  }
  @Test("local waits for a tap") func localWaitsForATap() {
    show(AppUiState(selectedSource: .LOCAL))
    #expect(refreshes == 0)
  }
  @Test("an offline, unconnected or busy server is left alone")
  func anOfflineUnconnectedOrBusyServerIsLeftAlone() {
    var offline = connected(.GRIMMORY)
    offline.sourceConnectivityBySource = [.GRIMMORY: .Offline]
    show(offline)
    show(
      connected(.GRIMMORY).withConnection(
        .GRIMMORY, .init(source: .GRIMMORY, hasStoredSession: false)))
    show(
      connected(.GRIMMORY).withConnection(
        .GRIMMORY,
        .init(source: .GRIMMORY, hasStoredSession: true, isConnecting: true, activeAction: .sync)))
    #expect(refreshes == 0)
    show(connected(.GRIMMORY))
    #expect(refreshes == 1)
  }
  @Test("each server keeps its own wait") func eachServerKeepsItsOwnWait() {
    show(connected(.GRIMMORY))
    show(connected(.KAVITA))
    #expect(refreshes == 2)
  }
}
