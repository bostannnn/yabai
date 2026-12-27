import AppCore
import CoreModel
import DataRepository
import Synchronization
import Testing

private struct Networks: AppNetworkConnectivityMonitor {
  let states: [AppNetworkState]
  var beforeNext: @Sendable (Int) -> Void = { _ in }
  var networkStateFlow: ModelFlow<AppNetworkState> {
    ModelFlow {
      let remaining = Mutex(states[...])
      return AsyncThrowingStream(unfolding: {
        let (index, next) = remaining.withLock { values in
          (values.startIndex, values.popFirst())
        }
        beforeNext(index)
        return next
      })
    }
  }
}

private struct Primary: RemoteServerAddressPreference {
  let apply: @Sendable () -> Void
  func preferPrimaryAddresses() async throws { apply() }
}

private final class AddressStore: SourceSessionStore {
  let sessionFlow: CurrentValueFlow<FixtureSession?>
  let record: @Sendable (SourceType) -> Void
  init(_ source: SourceType, record: @escaping @Sendable (SourceType) -> Void) {
    var session = FixtureSession(source, backup: true)
    session.activeBaseUrl = session.backupBaseUrl
    sessionFlow = CurrentValueFlow(session)
    self.record = record
  }
  func save(session: FixtureSession) async throws {
    sessionFlow.set(session)
    record(session.sourceType)
  }
  func clear() async throws { sessionFlow.set(nil) }
  var preference: any RemoteServerAddressPreference {
    SourceSessionServerAddressPreference(store: self) { session in
      var primary = session
      primary.activeBaseUrl = nil
      return primary
    }
  }
}

struct AppNetworkChangeCoordinatorTest {
  @Test func failedSessionSaveDoesNotStopHandoffs() async throws {
    struct Failing: RemoteServerAddressPreference {
      func preferPrimaryAddresses() async throws { throw PersistenceTestError.expected }
    }
    let trace = Mutex<[String]>([])
    let preferences = StoredSessionServerAddressPreference(preferences: [
      .KAVITA: Failing(), .GRIMMORY: Primary { trace.withLock { $0.append("primary") } }
    ])
    try await AppNetworkChangeCoordinator(
      networkConnectivityMonitor: Networks(states: [none, wifi, wifi, cellular]),
      serverAddressPreference: preferences
    ).observeNewConnections { trace.withLock { $0.append("retry") } }
    #expect(trace.withLock { $0 } == ["primary", "retry", "primary", "retry"])
  }

  private let wifi = AppNetworkState(isAvailable: true, defaultNetworkId: 100)
  private let cellular = AppNetworkState(isAvailable: true, defaultNetworkId: 200)
  private let none = AppNetworkState(isAvailable: false)

  @Test("a new connection is coming back online or switching networks while online")
  func aNewConnectionIsComingBackOnlineOrSwitchingNetworksWhileOnline() {
    #expect(!wifi.isNewConnectionAfter(previous: nil))
    #expect(wifi.isNewConnectionAfter(previous: none))
    #expect(cellular.isNewConnectionAfter(previous: wifi))
    #expect(!wifi.isNewConnectionAfter(previous: wifi))
    #expect(!none.isNewConnectionAfter(previous: wifi))
  }

  @Test("a handoff points the sources back at their primary address, then runs the retry")
  func aHandoffPointsTheSourcesBackAtTheirPrimaryAddressThenRunsTheRetry() async throws {
    let events = Mutex<[String]>([])
    let coordinator = AppNetworkChangeCoordinator(
      networkConnectivityMonitor: Networks(states: [wifi, cellular, none, cellular]) { index in
        // The next pull means the preceding network event has been fully processed.
        if index == 1 { #expect(events.withLock { $0 }.isEmpty) }
        if index == 2 || index == 3 { #expect(events.withLock { $0 } == ["primary", "retry"]) }
      },
      serverAddressPreference: Primary { events.withLock { $0.append("primary") } })
    #expect(events.withLock { $0 }.isEmpty)
    try await coordinator.observeNewConnections {
      events.withLock { $0.append("retry") }
    }
    let trace = events.withLock { $0 }
    #expect(trace == ["primary", "retry", "primary", "retry"])
  }

  @Test func addedNewNetworkPrefersEveryPrimaryBeforeCallbackAndSameNetworkDoesNothing() async throws {
    let saves = Mutex<[SourceType]>([])
    let k = AddressStore(.KAVITA) { source in saves.withLock { $0.append(source) } }
    let g = AddressStore(.GRIMMORY) { source in saves.withLock { $0.append(source) } }
    let preferences = StoredSessionServerAddressPreference(
      preferences: [.GRIMMORY: g.preference, .KAVITA: k.preference])
    try await AppNetworkChangeCoordinator(
      networkConnectivityMonitor: Networks(states: [wifi, wifi]), serverAddressPreference: preferences
    ).observeNewConnections { Issue.record("Initial and repeated networks must be ignored") }
    #expect(saves.withLock { $0 }.isEmpty)
    let retries = Mutex(0)
    try await AppNetworkChangeCoordinator(
      networkConnectivityMonitor: Networks(states: [wifi, cellular, cellular]),
      serverAddressPreference: preferences
    ).observeNewConnections {
      #expect(saves.withLock { $0 } == [.KAVITA, .GRIMMORY])
      for store in [k, g] {
        let session = try #require(store.sessionFlow.value)
        #expect(session.activeBaseUrl == nil)
        #expect(session.baseUrlCandidates().first == session.baseUrl)
        #expect(session.baseUrlCandidates().last == session.backupBaseUrl)
      }
      retries.withLock { $0 += 1 }
    }
    #expect(retries.withLock { $0 } == 1)
  }
}
