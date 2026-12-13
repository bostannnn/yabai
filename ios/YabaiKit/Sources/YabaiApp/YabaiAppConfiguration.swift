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
    return URLSession(configuration: configuration)
  }
}
