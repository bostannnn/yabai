import AppCore
import CoreModel
import FeatureSettings
import Testing

@testable import AppKavita

struct KavitaSyncStepsTest {
  @Test("book details fill the bar up to the save")
  func bookDetailsFillTheBarUpToTheSave() throws {
    #expect(KavitaSyncSteps.bookDetails(loaded: 0, total: 1_450).fraction == 0)
    #expect(
      KavitaSyncSteps.bookDetails(loaded: 725, total: 1_450).message
        == "Book details · 725 of 1,450 series")
    let allLoaded = try #require(KavitaSyncSteps.bookDetails(loaded: 1_450, total: 1_450).fraction)
    let saving = try #require(KavitaSyncSteps.saving(0).fraction)
    #expect(allLoaded < saving)
  }

  @Test("steps after the save each move the bar on")
  func stepsAfterTheSaveEachMoveTheBarOn() throws {
    let fills = try [
      KavitaSyncSteps.readingProgress(loaded: 3, total: 3), KavitaSyncSteps.saving(0.92),
      KavitaSyncSteps.saving(0.97), KavitaSyncSteps.uploadingProgress,
      KavitaSyncSteps.readingHistory, KavitaSyncSteps.uploadingJournal,
    ].map { step in try #require(step.fraction) }

    #expect(fills == Array(ModelOrderedSet(fills.sorted())))
  }

  @Test("saving the stored session again keeps a failed sync's error")
  func savingTheStoredSessionAgainKeepsAFailedSyncsError() throws {
    let failed = RemoteSourceConnectionUiState(
      source: SourceType.KAVITA,
      message: "Unable to sync Kavita: Server error",
      isError: true
    )

    let restored = failed.withStoredSession(
      session:
        KavitaStoredSession(
          displayName: "Kavita",
          baseUrl: "https://kavita.example",
          username: "reader",
          accessToken: "renewed-access-token",
          refreshToken: "refresh-token",
          apiKey: "api-key"
        )
    )

    #expect(restored.isError)
    #expect(restored.message == "Unable to sync Kavita: Server error")
  }
}
