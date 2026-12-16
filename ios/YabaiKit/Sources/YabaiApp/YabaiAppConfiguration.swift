import CoreModel
import CoreNetwork
import DataRepository
import Foundation

public struct YabaiAppConfiguration: Sendable {
  public var applicationSupport: URL
  public var caches: URL
  public var documents: URL
  public var fonts: URL?
  public var suiteName: @Sendable (String) -> String
  public var keychainService: String
  public var secureStorage: (any SessionSecureStorage)?
  public var configureSession: (@Sendable (URLSessionConfiguration) -> Void)?
  public var network: any AppNetworkConnectivityMonitor
  public var clock: @Sendable () -> Int64
  var syntheticLibraryCount: Int?
  var syntheticStartOnKavita = false
  #if DEBUG && targetEnvironment(simulator)
    var holdLoopbackStop = false
  #endif
  public var servers: Set<SourceType>

  public init(
    applicationSupport: URL = .applicationSupportDirectory, caches: URL = .cachesDirectory,
    documents: URL = .documentsDirectory,
    fonts: URL? = Bundle.main.url(forResource: "fonts", withExtension: nil),
    suiteName: @escaping @Sendable (String) -> String = { $0 },
    keychainService: String = Bundle.main.bundleIdentifier ?? "com.example.unifiedreader",
    secureStorage: (any SessionSecureStorage)? = nil,
    configureSession: (@Sendable (URLSessionConfiguration) -> Void)? = nil,
    network: any AppNetworkConnectivityMonitor = PathAppNetworkConnectivityMonitor(),
    clock: @escaping @Sendable () -> Int64 = currentEpochMillis,
    servers: Set<SourceType> = [.KAVITA, .GRIMMORY]
  ) {
    self.applicationSupport = applicationSupport
    self.caches = caches
    self.documents = documents
    self.fonts = fonts
    self.suiteName = suiteName
    self.keychainService = keychainService
    self.secureStorage = secureStorage
    self.configureSession = configureSession
    self.network = network
    self.clock = clock
    self.servers = servers
  }

  // CoreNetwork owns the cookie, cache, JSON and timeout defaults for both clients.
  func client(deepL: Bool = false) -> URLSession {
    let client = deepL
      ? buildHttpClient(connectTimeoutMillis: 8_000, socketTimeoutMillis: 15_000)
      : buildHttpClient()
    guard let configureSession else { return client }
    let configuration = client.configuration
    client.invalidateAndCancel()
    configureSession(configuration)
    let session = URLSession(configuration: configuration)
    #if DEBUG && targetEnvironment(simulator)
      if deepL, configuration.protocolClasses?.first == OfflineKeyProtocol.self {
        OfflineKeyProtocol.announceReady()
      }
    #endif
    return session
  }
}

#if DEBUG && targetEnvironment(simulator)
import os

// Unsigned simulator builds can exercise the fixture session in one process.
// Never persist fixture credentials or change the device's Keychain behavior.
private final class LoopFixtureStorage: SessionSecureStorage {
  private let values = OSAllocatedUnfairLock(initialState: [String: Data]())
  func read(account: String) throws -> Data? { values.withLock { $0[account] } }
  func write(account: String, data: Data) throws { values.withLock { $0[account] = data } }
  func delete(account: String) throws { values.withLock { $0[account] = nil } }
}

extension YabaiAppConfiguration {
  mutating func configureOfflineWalkthrough() {
    let process = ProcessInfo.processInfo
    if process.arguments.contains("-YabaiRejectTranslationKey"),
      process.environment["SIMULATOR_DEVICE_NAME"]?.hasPrefix("Loop QA ") == true {
      secureStorage = LoopFixtureStorage()
      configureSession = { configuration in
        configuration.protocolClasses = [OfflineKeyProtocol.self]
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
      }
      return
    }
    guard process.arguments.contains("-YabaiLoopbackSession"),
      let name = process.environment["SIMULATOR_DEVICE_NAME"],
      name.hasPrefix("Loop Offline ") || name.hasPrefix("Loop QA "),
      let id = process.environment["YABAI_LOOP_FIXTURE_ID"].flatMap(UUID.init(uuidString:))
    else { return }
    // A new namespace for every walk keeps the simulator's other catalogs untouched.
    let folder = "LoopOffline-" + id.uuidString
    applicationSupport.appendPathComponent(folder)
    documents.appendPathComponent(folder)
    caches.appendPathComponent(folder)
    holdLoopbackStop = process.environment["YABAI_LOOP_HOLD_STOP"] == "1"
    suiteName = { folder + "." + $0 }
    secureStorage = LoopFixtureStorage()
  }
}
#endif
