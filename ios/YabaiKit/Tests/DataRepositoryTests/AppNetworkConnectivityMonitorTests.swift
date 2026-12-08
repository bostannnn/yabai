import CoreModel
import CryptoKit
import DataRepository
import Foundation
import Testing

private final class FakePathSource: NetworkPathSource {
  let currentSnapshot: NetworkPathSnapshot
  struct State: Sendable {
    var starts = 0
    var cancels = 0
    var handler: (@Sendable (NetworkPathSnapshot) -> Void)?
  }
  let state = Recorder(State())
  init(_ initial: NetworkPathSnapshot) { currentSnapshot = initial }
  func start(_ update: @escaping @Sendable (NetworkPathSnapshot) -> Void) {
    state.update { $0.starts += 1; $0.handler = update }
  }
  func cancel() { state.update { $0.cancels += 1; $0.handler = nil } }
  func send(_ snapshot: NetworkPathSnapshot) { state.value.handler?(snapshot) }
}
struct AppNetworkConnectivityMonitorTests {
  @Test("a new connection is coming back online or switching networks while online")
  func aNewConnectionIsComingBackOnlineOrSwitchingNetworksWhileOnline() {
    let wifi = AppNetworkState(isAvailable: true, defaultNetworkId: 100)
    let cellular = AppNetworkState(isAvailable: true, defaultNetworkId: 200)
    let none = AppNetworkState(isAvailable: false)
    #expect(!wifi.isNewConnectionAfter(previous: nil))
    #expect(wifi.isNewConnectionAfter(previous: none))
    #expect(cellular.isNewConnectionAfter(previous: wifi))
    #expect(!wifi.isNewConnectionAfter(previous: wifi))
    #expect(!none.isNewConnectionAfter(previous: wifi))
  }
  private let wifi = NetworkPathInterface(type: "wifi", name: "en0")
  @Test func mappingIsStableAndUsesFirstInterfaceAndGatewaysInOrder() {
    let first = NetworkPathSnapshot(isSatisfied: true, interfaces: [wifi], gateways: ["192.168.1.1"])
    let state = first.appNetworkState()
    let identity = "4:wifi3:en011:192.168.1.1"
    // Gateway has eleven UTF-8 bytes; the concatenation is length-delimited.
    let hash = SHA256.hash(data: Data(identity.utf8)).prefix(8).reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    #expect(state == AppNetworkState(isAvailable: true, defaultNetworkId: Int64(bitPattern: hash)))
    #expect(first.appNetworkState() == state)
    #expect(NetworkPathSnapshot(isSatisfied: true, interfaces: [wifi, .init(type: "cellular", name: "pdp_ip0")], gateways: ["192.168.1.1"]).appNetworkState() == state)
    for changed in [
      NetworkPathSnapshot(isSatisfied: true, interfaces: [.init(type: "cellular", name: "pdp_ip0")], gateways: ["192.168.1.1"]),
      NetworkPathSnapshot(isSatisfied: true, interfaces: [wifi], gateways: ["192.168.2.1"]),
      NetworkPathSnapshot(isSatisfied: true, interfaces: [.init(type: "wifi", name: "en1")], gateways: ["192.168.1.1"]),
      NetworkPathSnapshot(isSatisfied: true),
    ] { #expect(changed.appNetworkState().isNewConnectionAfter(previous: state)) }
    #expect(NetworkPathSnapshot(isSatisfied: false, interfaces: [wifi], gateways: ["192.168.1.1"]).appNetworkState() == AppNetworkState(isAvailable: false))
    #expect(NetworkPathSnapshot(isSatisfied: true, gateways: ["a", "b"]).appNetworkState() !=
            NetworkPathSnapshot(isSatisfied: true, gateways: ["b", "a"]).appNetworkState())
  }
  @Test func flowStartsOnlyOnIterationEmitsInitialDeduplicatesAndCancels() async throws {
    let initial = NetworkPathSnapshot(isSatisfied: false)
    let source = FakePathSource(initial)
    let monitor = PathAppNetworkConnectivityMonitor(makePathSource: { source })
    let flow = monitor.networkStateFlow
    #expect(source.state.value.starts == 0)
    do {
      var iterator = flow.makeAsyncIterator()
      #expect(source.state.value.starts == 1)
      #expect(try await iterator.next() == initial.appNetworkState())
      source.send(initial)
      let connected = NetworkPathSnapshot(isSatisfied: true, interfaces: [wifi], gateways: ["one"])
      source.send(connected)
      #expect(try await iterator.next() == connected.appNetworkState())
      source.send(connected)
      let handoff = NetworkPathSnapshot(isSatisfied: true, interfaces: [wifi], gateways: ["two"])
      source.send(handoff)
      #expect(try await iterator.next() == handoff.appNetworkState())
    }
    #expect(source.state.value.cancels == 1)
  }
  @Test func cancellingConsumerStopsPathSourceAndAnotherIteratorGetsFreshSource() async throws {
    let sources = Recorder<[FakePathSource]>([])
    let monitor = PathAppNetworkConnectivityMonitor(makePathSource: {
      let source = FakePathSource(NetworkPathSnapshot(isSatisfied: false))
      sources.update { $0.append(source) }; return source
    })
    let started = AccessGate()
    let task = Task {
      for try await _ in monitor.networkStateFlow { await started.open() }
    }
    await started.wait()
    task.cancel()
    _ = try? await task.value
    #expect(sources.value.first?.state.value.cancels == 1)
    do {
      var next = monitor.networkStateFlow.makeAsyncIterator()
      #expect(try await next.next() == AppNetworkState(isAvailable: false))
    }
    #expect(sources.value.count == 2)
    #expect(sources.value.last?.state.value.cancels == 1)
  }
}
