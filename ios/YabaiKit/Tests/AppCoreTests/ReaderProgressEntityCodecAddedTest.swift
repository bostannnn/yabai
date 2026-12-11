import CoreDatabase
import CoreModel
import FeatureReaderCore
import Testing

@testable import AppCore

struct ReaderProgressEntityCodecAddedTest {
  @Test("Added: progress entity codec round trips every locator and sync state")
  func addedProgressEntityRoundTrip() {
    for locator in [LocatorType.PAGE, .CFI, .PERCENT] {
      for state in [SyncState.CLEAN, .DIRTY, .FAILED] {
        let progress = ReaderProgressSnapshot(
          itemId: "book", locatorType: locator, page: 4,
          cfi: "epubcfi(/6/2)", percent: 0.42, isFinished: true, isExplicitUnreadReset: true,
          syncState: state, updatedAtEpochMillis: 9876)
        #expect(progress.toEntity().toSnapshot() == progress)
        #expect(progress.toEntity().locatorType == locator.rawValue)
        #expect(progress.toEntity().syncState == state.rawValue)
      }
    }
  }
  @Test("Added: unknown or incorrectly cased entity enums fall back to PAGE and CLEAN")
  func addedUnknownEnumsFallBack() {
    for unknown in ["FUTURE", "page", "", " CLEAN "] {
      var entity = ReaderProgressSnapshot(
        itemId: "book", locatorType: .CFI, page: 3, cfi: "cfi", syncState: .FAILED,
        updatedAtEpochMillis: 7
      ).toEntity()
      entity.locatorType = unknown
      entity.syncState = unknown
      let snapshot = entity.toSnapshot()
      #expect(snapshot.locatorType == .PAGE)
      #expect(snapshot.syncState == .CLEAN)
      #expect(snapshot.page == 3)
      #expect(snapshot.cfi == "cfi")
      #expect(snapshot.updatedAtEpochMillis == 7)
    }
  }
}
