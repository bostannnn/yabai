import CoreModel
import DataRepository
import FeatureReaderCore
import Foundation
import Testing

@testable import AppCore

@MainActor final class AppProgressSyncNoticeControllerTest {
  private let offline = RemoteSourceUnavailableException(sourceType: .KAVITA)
  private var state = AppUiState()
  private func report(_ failures: [SourceProgressSyncFailure]) {
    AppProgressSyncNoticeController().reportFailures(failures: failures) { self.state = $0(self.state) }
  }

  @Test("offline queued sync failure does not show unable to sync notice")
  func offlineQueuedSyncFailureDoesNotShowUnableToSyncNotice() {
    report([.init(sourceType: .KAVITA, throwable: offline, artifact: .PROGRESS)])
    #expect(state.progressSyncNotice == nil)
  }

  @Test("real online attempt failure shows error notice")
  func realOnlineAttemptFailureShowsErrorNotice() {
    report([.init(sourceType: .KAVITA, throwable: PendingError(), artifact: .PROGRESS)])
    #expect(state.progressSyncNotice?.message == "Couldn't send your progress to Kavita")
    #expect(state.progressSyncNotice?.reason == "Progress rejected")
    #expect(state.progressSyncNotice?.canRetry == true)
    #expect(state.progressSyncNotice?.isError == true)
  }

  @Test("failures from several sources name them all and offer a retry")
  func failuresFromSeveralSourcesNameThemAllAndOfferARetry() {
    report([
      .init(sourceType: .KAVITA, throwable: PendingError(), artifact: .PROGRESS),
      .init(sourceType: .GRIMMORY, throwable: PendingError(), artifact: .JOURNAL_ENTRY),
    ])
    #expect(state.progressSyncNotice?.message == "Couldn't send your progress to Kavita and Grimmory")
    #expect(state.progressSyncNotice?.canRetry == true)
  }

  @Test("an unreachable source keeps its own message without a retry")
  func anUnreachableSourceKeepsItsOwnMessageWithoutARetry() {
    report([.init(sourceType: .KAVITA, throwable: offline, artifact: nil)])
    #expect(state.progressSyncNotice?.canRetry == false)
    #expect(state.progressSyncNotice?.reason == nil)
  }
}
