@testable import AppCore
import AppGrimmory
import AppKavita
@testable import CoreCommon
import CoreDatabase
import CoreGraphics
import CoreModel
import DataRepository
import FeatureDownloads
import FeatureLibrary
import FeatureLists
import FeatureSettings
import Foundation
import ImageIO
import Synchronization
import PreferencesTestSupport
import Testing
@testable import YabaiApp

final class MemoryKeychain: SessionSecureStorage {
  private let items = Mutex(ModelStringMap<Data>())
  func read(account: String) -> Data? { items.withLock { $0[account] } }
  func write(account: String, data: Data) { items.withLock { $0[account] = data } }
  func delete(account: String) { items.withLock { $0[account] = nil } }
}

private final class NoNetwork: URLProtocol, @unchecked Sendable {
  override class func canInit(with request: URLRequest) -> Bool { true }
  override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
  override func startLoading() {
    Issue.record("Unexpected HTTP request")
    client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
  }
  override func stopLoading() {}
}

private final class Paths: AppNetworkConnectivityMonitor {
  let subscribed = CurrentValueFlow(0)
  var networkStateFlow: ModelFlow<AppNetworkState> {
    ModelFlow { [subscribed] in
      AsyncThrowingStream { stream in
        subscribed.update { $0 += 1 }
        stream.yield(.init(isAvailable: false))
        stream.onTermination = { _ in subscribed.update { $0 -= 1 } }
      }
    }
  }
}

final class Sandbox: Sendable {
  let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  let storage = MemoryKeychain()
  private let preferences = temporarySuiteName()
  fileprivate let paths = Paths()
  let suites = Mutex(Set<String>())
  var config: YabaiAppConfiguration {
    YabaiAppConfiguration(
      applicationSupport: directory.appendingPathComponent("support"),
      caches: directory.appendingPathComponent("caches"),
      documents: directory.appendingPathComponent("documents"),
      suiteName: { [self] name in
        let suite = preferences + "." + name
        _ = suites.withLock { $0.insert(suite) }
        return suite
      }, secureStorage: storage, configureSession: { $0.protocolClasses = [NoNetwork.self] },
      network: paths, clock: { 123456 })
  }
  deinit {
    removeTemporarySuite(preferences)
    try? FileManager.default.removeItem(at: directory)
  }
}

/// The limit only ends a test that is stuck. These tests share the main actor with a hundred others and with slow
/// preference writes (`temporarySuiteName`), so on a busy Mac a wait that is going well can take many seconds.
@MainActor func eventually(
  timeout: Duration = .seconds(30), _ condition: () -> Bool, sourceLocation: SourceLocation = #_sourceLocation
) async throws {
  let limit = ContinuousClock.now + timeout
  while !condition() && ContinuousClock.now < limit { try await Task.sleep(for: .milliseconds(5)) }
  try #require(condition(), sourceLocation: sourceLocation)
}

@MainActor func stop(_ graph: YabaiAppGraph) async throws {
  graph.applicationScope.cancel()
  try await eventually {
    graph.applicationScope.trackedTaskCount == 0 && graph.ownerScope.trackedTaskCount == 0
  }
}

@MainActor func withAssemblyGraph(
  servers: Set<SourceType>? = nil, storage: (any SessionSecureStorage)? = nil,
  _ check: (AppStores) async throws -> Void
) async throws {
  let box = Sandbox()
  var config = box.config
  if let servers { config.servers = servers }
  if let storage { config.secureStorage = storage }
  let graph = try await YabaiAppGraph(configuration: config)
  defer { graph.cancel() }
  try await check(graph.stores)
  try await stop(graph)
}

@Suite @MainActor struct YabaiAppTests {
  @Test func buildsOfflineAndSharesSingletons() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    let stores = graph.stores
    #expect(FileManager.default.fileExists(atPath: box.config.applicationSupport.appendingPathComponent("yabai.sqlite").path))
    let suites = box.suites.withLock { $0 }
    #expect(graph.firstLaunchSuite == box.config.suiteName("first_launch"))
    #expect(suites.contains(graph.firstLaunchSuite))
    #expect(suites.subtracting([graph.firstLaunchSuite]).count == 15)
    #expect(stores.http.configuration.timeoutIntervalForRequest == 5)
    #expect(stores.deepLHTTP.configuration.timeoutIntervalForRequest == 15)
    #expect(stores.http.configuration.httpCookieStorage == nil)
    #expect(graph.owner.readerSessionStore as AnyObject === stores.sessions)
    #expect(graph.owner.comicReaderProgressStore as AnyObject === stores.comicSession)
    #expect(graph.owner.comicReaderPreferencesStore as AnyObject === stores.comicSession)
    #expect(graph.owner.comicPageSource as AnyObject === stores.pages)
    #expect(graph.services.pageCache as AnyObject === stores.pages)
    #expect(graph.services.pager as AnyObject === stores.remoteCatalog)
    #expect(graph.services.journal as AnyObject === stores.journal)
    #expect(graph.services.policy === stores.policy)
    #expect(graph.services.checks === stores.checks)
    #expect(graph.owner.toasts === graph.toasts)
    #expect(graph.owner.readerWorkCoordinator === stores.work)
    #expect(graph.services.initial.route as AnyObject === stores.preferences.route)
    #expect(graph.lists.store as AnyObject === stores.lists)
    #if os(iOS)
    #expect(graph.owner.readerFactories.map(\.id) == ["comics", "epub", "pdf"])
    #else
    #expect(graph.owner.readerFactories.map(\.id) == ["comics", "pdf"])
    #endif
    #expect(graph.tags.sortings == nil && graph.lists.shelves == nil)
    #expect(!stores.sessions.isHydratedFlow.value)
    #expect(box.paths.subscribed.value == 0)
    try await stop(graph)
  }

  @Test(arguments: [[SourceType.KAVITA, .GRIMMORY], [.KAVITA], [.GRIMMORY], []])
  func sourceBindings(_ expected: [SourceType]) async throws {
    let box = Sandbox()
    var config = box.config
    config.servers = Set(expected)
    let graph = try await YabaiAppGraph(configuration: config)
    let sources = graph.stores.contributions
    #expect(sources.orderedSources.map(\.key) == expected)
    #expect(sources.remoteSources.inSourceOrder.map(\.sourceType) == expected)
    #expect(sources.covers.inSourceOrder.map(\.sourceType) == expected)
    #expect(sources.healthChecks.inSourceOrder.map(\.sourceType) == expected)
    #expect(sources.downloads.inSourceOrder.map(\.sourceType) == expected)
    #expect(sources.progressSyncs.inSourceOrder.map(\.sourceType) == expected)
    #expect(sources.journalPushers.inSourceOrder.map(\.sourceType) == expected)
    #expect(Set(sources.coverAccess.keys) == Set(expected))
    #expect(Set(sources.descriptions.keys) == Set(expected))
    #expect(Set(sources.addressPreferences.keys) == Set(expected))
    #expect(Set(sources.serverLists.keys) == Set(expected))
    #expect(Set(sources.comicPages.keys) == Set(expected.filter { $0 == .KAVITA }))
    #expect(Set(sources.documentReadCaches.keys) == Set(expected.filter { $0 == .GRIMMORY }))
    let stores = graph.stores.serverLists.all
    #expect(stores.map(\.sourceType) == expected.flatMap { [$0, $0] })
    let kinds: [UserListKind] = expected.flatMap {
      $0 == .KAVITA ? [.ServerReadingList, .ServerCollection] : [.ServerMagicShelf, .ServerShelf]
    }
    #expect(stores.map(\.kind) == kinds)
    if expected.contains(.KAVITA) {
      #expect(sources.wantToRead is KavitaWantToReadAdapter)
      #expect(sources.comicPages[.KAVITA] is KavitaPageSource)
    }
    try await graph.start()
    try await eventually { graph.stores.sessions.isHydratedFlow.value }
    try await stop(graph)
  }

  @Test func emptyLibraryAndApplicationCancellation() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    let initial = graph.owner.uiState
    #expect(initial.topLevel == .Library)
    #expect(initial.sourceOrder == [.KAVITA, .GRIMMORY, .LOCAL])
    #expect(initial.selectedSource == .KAVITA)
    #expect(initial.items.isEmpty && initial.visibleItems.isEmpty)
    #expect(initial.libraries.map(\.title) == ["Comics", "Magazines", "Books", "Local imports"])
    #expect(initial.isRemoteItemLocalStateKnown && !initial.isRemoteItemLocalStateRefreshing)
    #expect(initial.themeMode == .system && graph.startupTheme == .system)
    #expect(initial.hydratedSources.isEmpty)
    #expect(graph.lists.shelves == nil && graph.lists.finishedLists == nil)
    async let first: Void = graph.start()
    async let second: Void = graph.start()
    _ = try await (first, second)
    let state = graph.owner.uiState
    #expect(state.items.isEmpty && state.selectedItemId == nil && state.activeReader == nil)
    #expect(state.orderedRemoteConnections().allSatisfy { $0.isSessionKnown && !$0.hasStoredSession })
    #expect(graph.owner.downloadsSnapshot.entries.isEmpty)
    try await eventually {
      graph.tags.sortings != nil && graph.lists.shelves != nil && graph.lists.finishedLists != nil
        && graph.stores.comicSession.isHydratedFlow.value
        && graph.owner.uiState.hydratedSources.count == SourceType.allCases.count
    }
    #expect(box.paths.subscribed.value == 1)
    graph.stores.policy.markReachable(.KAVITA)
    try await eventually { graph.owner.uiState.sourceConnectivityBySource[.KAVITA] == .Online }
    let id = try await graph.stores.lists.createList(name: "Read later")
    try await eventually { graph.lists.lists.contains { $0.id == id } }
    #expect(graph.lists.lists.first { $0.id == id }?.createdAtEpochMillis == 123456)
    try await graph.stores.remoteCatalog.replaceSourceCatalog(
      sourceType: .KAVITA, libraries: [
        .init(id: "s45", sourceType: "KAVITA", title: "Test", remoteId: "45", contentType: "COMICS")
      ], items: [], syncGroups: [])
    try await eventually { graph.owner.uiState.libraries.contains { $0.id == "s45" } }
    #expect(graph.stores.catalog.getLibraries().contains { $0.id == "s45" })
    try await stop(graph)
    #expect(box.paths.subscribed.value == 0)
    #expect(graph.ownerScope.isCancelled)
    graph.stores.policy.markUnavailable(.KAVITA)
    try await graph.stores.lists.deleteList(listId: id)
    try await graph.start()
    #expect(graph.owner.uiState.sourceConnectivityBySource[.KAVITA] == .Online)
    #expect(graph.lists.lists.contains { $0.id == id })
  }

  @Test func storedSessionAndIndependentGraphs() async throws {
    let first = Sandbox(), second = Sandbox()
    let session = KavitaStoredSession(
      displayName: "My library", baseUrl: "https://library.invalid", username: "reader",
      accessToken: "fixture", refreshToken: nil, apiKey: nil)
    try await KeychainKavitaCredentialStore(storage: first.storage).save(session: session)
    let theme = UserDefaultsStartupPreferences(suiteName: first.config.suiteName("unified_reader_startup_preferences"))
    theme.putStringApplied("graphite", forKey: "theme_mode")
    let a = try await YabaiAppGraph(configuration: first.config)
    let b = try await YabaiAppGraph(configuration: second.config)
    #expect(a.startupTheme == .graphite && b.startupTheme == .system)
    #expect(a.applicationScope !== b.applicationScope && a.ownerScope !== b.ownerScope)
    #expect(a.owner !== b.owner && a.lists !== b.lists && a.toasts !== b.toasts)
    #expect(a.stores.sessions !== b.stores.sessions && a.stores.catalog !== b.stores.catalog)
    #expect(a.stores.policy !== b.stores.policy && a.stores.pages !== b.stores.pages)
    #expect(a.stores.remoteCatalog !== b.stores.remoteCatalog && a.translation !== b.translation)
    try await a.start()
    let connected = a.owner.uiState.connection(.KAVITA)
    #expect(connected.hasStoredSession && connected.isSessionKnown)
    #expect(connected.username == session.username && connected.baseUrl == session.baseUrl)
    #expect(!a.owner.uiState.connection(.GRIMMORY).hasStoredSession)
    try await b.start()
    #expect(!b.owner.uiState.connection(.KAVITA).hasStoredSession)
    try await stop(a)
    #expect(!b.ownerScope.isCancelled && second.paths.subscribed.value == 1)
    try await stop(b)
  }
}

extension YabaiAppTests {
  @Test func startupRecoversInterruptedDownloadsAndInvalidatesSolidArchives() async throws {
    let box = Sandbox()
    let root = box.config.caches.appendingPathComponent("comic-archives-solid")
    let marker = root.appendingPathComponent("stale")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try Data([1]).write(to: marker)
    let graph = try await YabaiAppGraph(configuration: box.config)
    let queued = QueuedDownloadItem(
      id: "book", sourceType: .KAVITA, libraryId: "library", remoteId: "11",
      remoteFileId: nil, remoteFileType: nil, title: "Test", formatName: "CBZ", pageCount: 1)
    try await graph.stores.downloads.putEntry(entry: .init(
      id: "interrupted", selectedItemId: queued.id, selectedItemTitle: queued.title, sourceType: .KAVITA,
      actionItems: [queued], trackedItemIds: ["book"], completedItemIds: [], status: .Canceling,
      createdAtEpochMillis: 1, updatedAtEpochMillis: 2))
    #expect(FileManager.default.fileExists(atPath: marker.path))
    try await graph.start()
    try await eventually { graph.owner.downloadsSnapshot.entries.first?.status == .Canceled }
    #expect(graph.owner.downloadsSnapshot.entries.first?.completedAtEpochMillis == 123456)
    #expect(!FileManager.default.fileExists(atPath: marker.path))
    try await stop(graph)
  }

  @Test func readerAndLibraryProvidersUseSharedStores() async throws {
    let box = Sandbox()
    box.storage.write(account: "deepl_key", data: Data("fixture".utf8))
    let graph = try await YabaiAppGraph(configuration: box.config)
    graph.translation.startPreferences()
    try await eventually { graph.translation.state.value.deepL.hasKey }
    let item = ReadableItem(id: "book", sourceType: .KAVITA, libraryId: "library", title: "Test", format: .PDF)
    let provider = graph.stores.documentProvider()
    #expect(try await provider(item) == nil)
    let folder = box.config.applicationSupport.appendingPathComponent("kavita-documents")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("book.pdf")
    try Data([1]).write(to: file)
    #expect(graph.stores.availability.hasStoredDocument(item: item))
    #expect(try await provider(item) == file)
    let window = graph.owner.libraryGridPagingData(source: .KAVITA, sortMode: .TITLE, filters: .init())
    try await window.refresh()
    #expect(window.itemCount == 0)
    let screen = LibraryScreenState(input: .init(source: .KAVITA, browseContextKey: "test"), paging: window)
    graph.bindLibraryProviders(to: screen)
    let badges = try #require(screen.badgeResolver)
    let result = try await badges([item])
    #expect(result.locallyAvailableItemIds.contains("book"))
    let alphabet = try #require(screen.alphabetProvider)
    var sections = alphabet(.TITLE).makeAsyncIterator()
    #expect(try await sections.next()?.isEmpty == true)
    try await stop(graph)
    #expect(graph.ownerScope.isCancelled)
  }

  @Test func bookReaderPrefersDownloadsThenFallsBackToGrimmoryCacheOffline() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    graph.stores.policy.markUnavailable(.GRIMMORY)
    let item = ReadableItem(
      id: "book", sourceType: .GRIMMORY, libraryId: "library", remoteId: "42", remoteFileId: "99",
      title: "Test", format: .EPUB)
    let provider = graph.stores.documentProvider()
    let name = item.grimmoryCacheFileName(extension: "epub")
    let cached = box.config.caches.appendingPathComponent("grimmory-reader-documents")
      .appendingPathComponent(name)
    let stored = box.config.applicationSupport.appendingPathComponent("grimmory-documents")
      .appendingPathComponent(name)
    #expect(try await provider(item) == nil)
    for file in [cached, stored] {
      try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try Data([1]).write(to: file)
      #expect(try await provider(item) == file)
    }
    let source = try #require(graph.stores.contributions.downloads[.GRIMMORY])
    #expect(try await source.deleteStoredDocument(item: item))
    #expect(try await provider(item) == cached)
    try await stop(graph)
  }

  @Test func coverLoaderDecodesLocalImageAndPalettePixels() async throws {
    let box = Sandbox()
    let graph = try await YabaiAppGraph(configuration: box.config)
    let url = box.directory.appendingPathComponent("cover.png")
    let context = try #require(CGContext(
      data: nil, width: 2, height: 3, bitsPerComponent: 8, bytesPerRow: 8,
      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 2, height: 3))
    let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
    CGImageDestinationAddImage(destination, try #require(context.makeImage()), nil)
    try #require(CGImageDestinationFinalize(destination))
    let loader = graph.coverLoader
    let image = try await loader.load(.init(imageURL: url.absoluteString, variant: .Grid))
    #expect(image?.width == 2 && image?.height == 3)
    let pixels = await loader.smallCoverPixels(imageUrl: url.absoluteString, width: 60, height: 60)
    #expect(pixels?.count == 60 * 90)
    #expect(pixels?.allSatisfy { $0 == Int32(bitPattern: 0xffff0000) } == true)
    try await stop(graph)
  }

  @Test func releasingGraphDropsDownloadAndReaderDependencies() async throws {
    let box = Sandbox()
    weak var download: AnyObject?
    weak var work: AnyObject?
    do {
      let graph = try await YabaiAppGraph(configuration: box.config)
      try await graph.start()
      download = graph.stores.contributions.downloads[.KAVITA] as AnyObject?
      work = graph.stores.work
      #expect(download != nil && work != nil)
      try await stop(graph)
    }
    #expect(download == nil)
    #expect(work == nil)
  }
}
