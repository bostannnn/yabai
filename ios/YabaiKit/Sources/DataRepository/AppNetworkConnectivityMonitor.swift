import CoreModel
import Foundation
import Network
import Synchronization

public struct AppNetworkState: Hashable, Sendable {
  public let isAvailable: Bool
  public let defaultNetworkId: Int64?
  public init(isAvailable: Bool, defaultNetworkId: Int64? = nil) {
    self.isAvailable = isAvailable; self.defaultNetworkId = defaultNetworkId
  }
  public func isNewConnectionAfter(previous: AppNetworkState?) -> Bool {
    guard isAvailable, let previous else { return false }
    return !previous.isAvailable || previous.defaultNetworkId != defaultNetworkId
  }
}
public protocol AppNetworkConnectivityMonitor: Sendable {
  var networkStateFlow: ModelFlow<AppNetworkState> { get }
}
public struct NetworkPathInterface: Hashable, Sendable {
  public let type: String
  public let name: String
  public init(type: String, name: String) { self.type = type; self.name = name }
}
public struct NetworkPathSnapshot: Hashable, Sendable {
  public let isSatisfied: Bool
  public let interfaces: [NetworkPathInterface]
  public let gateways: [String]
  public init(isSatisfied: Bool, interfaces: [NetworkPathInterface] = [], gateways: [String] = []) {
    self.isSatisfied = isSatisfied; self.interfaces = interfaces; self.gateways = gateways
  }
  public func appNetworkState() -> AppNetworkState {
    guard isSatisfied else { return AppNetworkState(isAvailable: false) }
    let parts = [interfaces.first?.type ?? "", interfaces.first?.name ?? ""] + gateways
    let identity = parts.map { "\($0.utf8.count):\($0)" }.joined()
    let prefix = Array(identity.utf8).sha256().prefix(8)
    let value = prefix.reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    return AppNetworkState(isAvailable: true, defaultNetworkId: Int64(bitPattern: value))
  }
}
public protocol NetworkPathSource: Sendable {
  var currentSnapshot: NetworkPathSnapshot { get }
  func start(_ update: @escaping @Sendable (NetworkPathSnapshot) -> Void)
  func cancel()
}
public struct PathAppNetworkConnectivityMonitor: AppNetworkConnectivityMonitor {
  private let makePathSource: @Sendable () -> any NetworkPathSource
  /// A fresh source per iterator: NWPathMonitor cannot be restarted after cancellation.
  public init(makePathSource: @escaping @Sendable () -> any NetworkPathSource = { SystemNetworkPathSource() }) {
    self.makePathSource = makePathSource
  }
  public var networkStateFlow: ModelFlow<AppNetworkState> {
    ModelFlow {
      let source = makePathSource()
      let last = Mutex<AppNetworkState?>(nil)
      return AsyncThrowingStream { continuation in
        let emit: @Sendable (NetworkPathSnapshot) -> Void = { snapshot in
          let value = snapshot.appNetworkState()
          last.withLock {
            guard $0 != value else { return }
            $0 = value
            continuation.yield(value)
          }
        }
        emit(source.currentSnapshot)
        source.start(emit)
        continuation.onTermination = { _ in source.cancel() }
      }
    }
  }
}
public final class SystemNetworkPathSource: NetworkPathSource {
  private let monitor = NWPathMonitor()
  private let queue = DispatchQueue(label: "yabai.network-path")
  public init() {}
  public var currentSnapshot: NetworkPathSnapshot { Self.snapshot(monitor.currentPath) }
  public func start(_ update: @escaping @Sendable (NetworkPathSnapshot) -> Void) {
    monitor.pathUpdateHandler = { update(Self.snapshot($0)) }
    monitor.start(queue: queue)
  }
  public func cancel() { monitor.cancel() }
  private static func snapshot(_ path: NWPath) -> NetworkPathSnapshot {
    NetworkPathSnapshot(isSatisfied: path.status == .satisfied,
      interfaces: path.availableInterfaces.map {
        let type: String
        switch $0.type {
        case .wifi: type = "wifi"
        case .cellular: type = "cellular"
        case .wiredEthernet: type = "wiredEthernet"
        case .loopback: type = "loopback"
        case .other: type = "other"
        @unknown default: type = "unknown"
        }
        return NetworkPathInterface(type: type, name: $0.name)
      }, gateways: path.gateways.map { String(describing: $0) })
  }
}
