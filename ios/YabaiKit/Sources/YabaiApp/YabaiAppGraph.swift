import AppCore
import CoreCommon
import CoreModel
import FeatureLibrary
import FeatureReaderComics
import FeatureReaderCore
import FeatureSettings
import FeatureTranslation
import Foundation
import OSLog
import YabaiUI

/// Retain one graph for the process. Install the theme and translation presenter
/// on the root, and call start once the graph belongs to the application.
@MainActor public final class YabaiAppGraph {
  public let applicationScope: TaskScope
  let ownerScope: TaskScope
  public let stores: AppStores
  public let services: AppStateServices
  public let owner: AppViewModel
  public let lists: AppListsViewModel
  public let tags: AppLibraryTagsViewModel
  public let translation: TranslationService
  public let preparer: SwiftUITranslationModelPreparer
  public let coverLoader: AppCoverLoader
  public let palettes: LibraryCoverPalettes
  public let toasts: AppToastState
  public let readerFactories: [any ReaderScreenFactory]
  public var startupTheme: ThemeMode { stores.preferences.startupTheme }

  private let caches: URL
  let firstLaunchSuite: String
  private let seed: SyntheticLibrarySeeder?
  private var preparation: Task<Void, Error>?
  private var started = false

  public init(configuration config: YabaiAppConfiguration = .init()) async throws {
    let scope = TaskScope()
    let ownerScope = TaskScope()
    applicationScope = scope
    self.ownerScope = ownerScope
    caches = config.caches
    firstLaunchSuite = config.suiteName("first_launch")
    seed = config.syntheticLibraryCount.map {
      SyntheticLibrarySeeder(count: $0, firstLaunchSuite: config.suiteName("first_launch"),
        startOnKavita: config.syntheticStartOnKavita)
    }
    do {
      let stores = try await AppStores.open(config, scope: scope)
      try Task.checkCancellation()
      self.stores = stores
      coverLoader = AppCoverLoader(http: stores.http, resolver: stores.coverResolver)
      palettes = .init(cacheDirectory: config.caches, pixelSource: coverLoader)
      preparer = SwiftUITranslationModelPreparer()
      translation = stores.translationService(scope: scope, preparer: preparer)
      readerFactories = stores.readerFactories(scope: scope, config: config, translation: translation)
      toasts = AppToastState()
      services = stores.stateServices(
        config: config, applicationScope: scope, ownerScope: ownerScope,
        factories: readerFactories, toasts: toasts)
      owner = try AppViewModel(services: services, scope: ownerScope)
      lists = .init(
        store: stores.lists, serverLists: stores.serverLists, serverWantToRead: stores.contributions.wantToRead,
        listPreferences: stores.listPreferences, scope: scope)
      tags = .init(store: stores.tagChoices, scope: scope)
      // The owner can be cleared independently. Even a paging window requested
      // for the first frame, before start(), must end with the application.
      let lifetime = AsyncStream<Void>.makeStream()
      scope.launch {
        await withTaskCancellationHandler {
          for await _ in lifetime.stream {}
        } onCancel: { ownerScope.cancel() }
      }
    } catch {
      scope.cancel()
      ownerScope.cancel()
      throw error
    }
  }

  public func start() async throws {
    try await start(clearArchives: RarComicArchiveCodec.clearLocalArchiveCache)
  }

  func start(clearArchives: @escaping @Sendable (URL) async throws -> Void) async throws {
    guard !started, !applicationScope.isCancelled else { return }
    try Task.checkCancellation()
    // A previous process may have died between invalidation and deletion.
    // Close the reader gate before publishing the graph. Only the optional seed delays startup.
    if preparation == nil {
      preparation = applicationScope.launch { [applicationScope, caches, seed, owner, stores] in
        try Task.checkCancellation()
        let gate = RarComicArchiveCodec.startupLock(cacheDirectory: caches)
        try await gate.lock()
        RarComicArchiveCodec.invalidateLocalArchiveCache(cacheDirectory: caches)
        applicationScope.launch {
          defer { gate.unlock() }
          try await clearArchives(caches)
        }
        try await seed?.run(stores: stores, owner: owner)
      }
    }
    try await preparation?.value
    try Task.checkCancellation()
    guard !started, !applicationScope.isCancelled else { return }
    started = true
    let scope = applicationScope
    scope.launch { [sessions = stores.sessions, toasts] in
      try await AppToasts.observeReaderWrites(sessions, toasts: toasts)
    }
    scope.launch(stores.remoteCatalog.catalogObservation())
    scope.launch { [lists] in await lists.observeLists() }
    scope.launch { [tags] in try await Self.observeTags(tags) }
    scope.launch { [startup = stores.startup] in try await startup.initialize() }
    // AppOwnerStartup owns session observation, pending uploads, retries and hydration.
    do { try owner.start() } catch {
      cancel()
      throw error
    }
    prepareInitialCovers()
  }

  static func observeTags(_ tags: AppLibraryTagsViewModel) async throws {
    for attempt in 0...1 {
      try Task.checkCancellation()
      do {
        try await tags.observeSortings()
        return
      } catch {
        try Task.checkCancellation()
        if isCancellation(error) { throw CancellationError() }
        Logger(subsystem: "yabai", category: "Tags").error("Couldn’t observe tag sorting")
        if attempt == 0 { try await Task.sleep(for: .seconds(1)) }
      }
    }
  }

  public func cancel() {
    ownerScope.cancel()
    applicationScope.cancel()
  }

  deinit {
    ownerScope.cancel()
    applicationScope.cancel()
    stores.http.invalidateAndCancel()
    stores.deepLHTTP.invalidateAndCancel()
  }
}
