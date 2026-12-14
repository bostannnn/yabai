import AppCore
import AppGrimmory
import AppKavita
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLists
import Testing
@testable import YabaiApp

// A dictionary literal alone cannot guarantee Grimmory-first iteration in Swift.
private func grimmoryFirst<Value>(_ map: [SourceType: Value]) throws -> KeyValuePairs<SourceType, Value> {
  let grimmory = try #require(map[.GRIMMORY])
  let kavita = try #require(map[.KAVITA])
  return [.GRIMMORY: grimmory, .KAVITA: kavita]
}

private struct RecordingPreference: RemoteServerAddressPreference {
  let source: SourceType
  let delegate: any RemoteServerAddressPreference
  let calls: CurrentValueFlow<[SourceType]>

  func preferPrimaryAddresses() async throws {
    calls.update { $0.append(source) }
    try await delegate.preferPrimaryAddresses()
  }
}

@Suite("Finding 3 · RemoteSourceAssemblyTest") @MainActor
struct RemoteSourceAssemblyTest {
  @Test("health checks keep the existing order regardless of map iteration order")
  func healthChecksKeepTheExistingOrderRegardlessOfMapIterationOrder() async throws {
    try await withAssemblyGraph { stores in
      let maps = stores.contributions
      let expected: [SourceType] = [.KAVITA, .GRIMMORY]
      let checks = try grimmoryFirst(maps.healthChecks)
      #expect(checks.map(\.key) == [.GRIMMORY, .KAVITA])
      #expect(contributionsInSourceOrder(checks).map(\.sourceType) == expected)
      #expect(try contributionsInSourceOrder(grimmoryFirst(maps.downloads)).map(\.sourceType) == expected)
      #expect(try contributionsInSourceOrder(grimmoryFirst(maps.progressSyncs)).map(\.sourceType) == expected)
      #expect(try contributionsInSourceOrder(grimmoryFirst(maps.journalPushers)).map(\.sourceType) == expected)
      let lists = provideServerListStores(sources: maps.serverLists)
      #expect(lists.all.map(\.sourceType) == [.KAVITA, .KAVITA, .GRIMMORY, .GRIMMORY])
    }
  }

  @Test("absent source contributions assemble empty collections")
  func absentSourceContributionsAssembleEmptyCollections() async throws {
    try await withAssemblyGraph(servers: []) { stores in
      let maps = stores.contributions
      #expect(maps.healthChecks.inSourceOrder.isEmpty)
      #expect(maps.downloads.inSourceOrder.isEmpty)
      #expect(maps.progressSyncs.inSourceOrder.isEmpty)
      #expect(maps.journalPushers.inSourceOrder.isEmpty)
      #expect(stores.serverLists.all.isEmpty)
    }
  }

  @Test("address preferences run only when requested and in existing source order")
  func addressPreferencesRunOnlyWhenRequestedAndInExistingSourceOrder() async throws {
    let storage = MemoryKeychain()
    let k = KavitaStoredSession(
      displayName: "Kavita", baseUrl: "https://k.invalid", backupBaseUrl: "https://backup-k.invalid",
      activeBaseUrl: "https://backup-k.invalid", username: "reader", accessToken: "fixture",
      refreshToken: nil, apiKey: nil)
    let g = GrimmoryStoredSession(
      displayName: "Grimmory", baseUrl: "https://g.invalid", backupBaseUrl: "https://backup-g.invalid",
      activeBaseUrl: "https://backup-g.invalid", username: "reader", accessToken: "fixture",
      refreshToken: "refresh")
    try await KeychainKavitaCredentialStore(storage: storage).save(session: k)
    try await KeychainGrimmoryCredentialStore(storage: storage).save(session: g)

    try await withAssemblyGraph(storage: storage) { stores in
      let maps = stores.contributions
      let calls = CurrentValueFlow<[SourceType]>([])
      var preferences: [SourceType: any RemoteServerAddressPreference] = [:]
      for source in [SourceType.GRIMMORY, .KAVITA] {
        let delegate = try #require(maps.addressPreferences[source])
        preferences[source] = RecordingPreference(source: source, delegate: delegate, calls: calls)
      }
      let preference = StoredSessionServerAddressPreference(preferences: preferences)
      let kavita = try #require(maps.remoteSources[.KAVITA]).sessionFlow
      let grimmory = try #require(maps.remoteSources[.GRIMMORY]).sessionFlow
      #expect(calls.value.isEmpty)
      #expect(kavita.value as? KavitaStoredSession == k)
      #expect(grimmory.value as? GrimmoryStoredSession == g)
      try await preference.preferPrimaryAddresses()
      #expect(calls.value == [.KAVITA, .GRIMMORY])
      #expect(kavita.value as? KavitaStoredSession == k.copy { $0.activeBaseUrl = nil })
      #expect(grimmory.value as? GrimmoryStoredSession == g.copy { $0.activeBaseUrl = nil })
      try await StoredSessionServerAddressPreference(preferences: [:]).preferPrimaryAddresses()
      #expect(calls.value == [.KAVITA, .GRIMMORY])
    }
  }
}
