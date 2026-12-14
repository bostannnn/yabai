import AppCore
import AppGrimmory
import AppKavita
import CoreModel
import DataRepository
import Testing

struct RemoteSourceConnectivityStartupIntegrationTest {
  @Test("startup probe does not call configured source APIs without source budget")
  func noSourceBudget() async throws {
    let kavita = RecordingStartupKavitaApi()
    let grimmory = RecordingStartupGrimmoryApi()
    let coordinator = RemoteSourceConnectivityStartupCoordinator(
      healthChecks: [
        KavitaRemoteSourceHealthCheck(
          kavitaApiFactory: ClosureKavitaApiFactory { _ in kavita },
          kavitaCredentialStore: FakeKavitaCredentialStore(.init(
            displayName: "Kavita", baseUrl: "https://kavita", username: "reader",
            accessToken: "kavita-access", refreshToken: "kavita-refresh", apiKey: "kavita-api-key"))),
        GrimmoryRemoteSourceHealthCheck(
          grimmoryApiFactory: ClosureGrimmoryApiFactory { _ in grimmory },
          grimmoryCredentialStore: FakeGrimmoryCredentialStore(.init(
            displayName: "Grimmory", baseUrl: "https://grimmory", username: "reader",
            accessToken: "grimmory-access", refreshToken: "grimmory-refresh")))
      ], remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy())

    try await coordinator.checkConfiguredSources()

    #expect(kavita.getLibrariesCalls == 0)
    #expect(kavita.refreshSessionCalls == 0)
    #expect(grimmory.refreshSessionCalls == 0)
    #expect(coordinator.currentStates() == [:])
  }
}
