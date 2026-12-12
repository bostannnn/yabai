import AppCore
import CoreCommon
import CoreModel
import DataLocal
import FeatureNavigation
import FeatureReaderCore
import Foundation
import Testing
@testable import DataRepository

struct OwnerNavigationStore: SourceNavigationPreferencesStore {
  let preferencesFlow = CurrentValueFlow(SourceNavigationPreferences(sourceOrder: [.KAVITA, .GRIMMORY]))
  func setSourceOrder(sourceOrder: [SourceType]) async throws {
    preferencesFlow.set(.init(sourceOrder: sourceOrder))
  }
}

final class OwnerRouteStore: AppActiveRouteStore {
  let saved = CurrentValueFlow<AppActiveRouteSnapshot?>(nil)
  let events: CurrentValueFlow<[String]>
  init(_ events: CurrentValueFlow<[String]> = .init([])) { self.events = events }
  func restore() -> AppActiveRouteSnapshot? { saved.value }
  func save(snapshot: AppActiveRouteSnapshot) {
    saved.set(snapshot)
    events.update { $0.append("save") }
  }
}

struct OwnerHydration: AppStartupTasks, RemoteCatalogHydrator, LocalDocumentHydrator, ReaderSessionHydrator {
  let action: @Sendable () async throws -> Void
  func hydrate() async throws { try await action() }
  func initialize() async throws { try await action() }
}

@MainActor private struct InitialFixture {
  let events = CurrentValueFlow<[String]>([])
  let factory: AppInitialUiStateFactory
  let sessions = PendingStore()

  init(route: AppActiveRouteSnapshot? = nil) {
    let events = self.events
    func recording(_ name: String) -> OwnerHydration {
      OwnerHydration { events.update { $0.append(name) } }
    }
    let store = OwnerRouteStore()
    store.saved.set(route)
    let catalog = LibraryTestCatalog([libraryBook()])
    catalog.isHydratedFlow.set(false)
    let local = LibraryTestDocuments()
    factory = .init(
      navigationController: .init(sourceNavigationStateCoordinator: .init(preferencesStore: OwnerNavigationStore())),
      activeRouteStore: store,
      appStateHydrator: .init(
        appStartupTasks: recording("startup"), remoteCatalogHydrator: recording("remote"),
        localDocumentHydrator: recording("local"), readerSessionHydrator: recording("reader")),
      catalogSnapshotsUseCase: .init(
        settingsPreferencesStore: catalog, libraryRepository: catalog, readableItemRepository: catalog,
        remoteCatalogReadiness: catalog, localDocumentRepository: local, readerSessionStore: sessions,
        libraryStateAssembler: .init(localDocumentRepository: local, remoteDownloadDataSources: [])),
      libraryStateRecomputeCoordinator: .init(
        libraryDerivedStateComputer: .init(),
        libraryShelvesStateComputer: .init(seriesContinuationResolver: .init())))
  }

  func calls(_ name: String) -> Int { events.value.filter { $0 == name }.count }
}

@MainActor struct AppInitialUiStateFactoryTest {
  @Test("create builds initial shell from in-memory catalog without hydrating")
  func createBuildsInitialShellFromInMemoryCatalogWithoutHydrating() throws {
    let f = InitialFixture()
    let state = try f.factory.create()
    #expect(state.items.map(\.id) == ["book-1"])
    #expect(f.events.value.isEmpty)
    #expect(f.calls("startup") == 0)
    #expect(f.calls("remote") == 0)
    #expect(f.calls("local") == 0)
    #expect(f.calls("reader") == 0)
  }

  @Test("create applies restored route source without hydrating")
  func createAppliesRestoredRouteSourceWithoutHydrating() throws {
    let f = InitialFixture(route: .init(topLevel: .Library, selectedSource: .GRIMMORY))
    let state = try f.factory.create()
    #expect(state.selectedSource == .GRIMMORY)
    #expect(state.items.map(\.id) == ["book-1"])
    #expect(!state.isSelectedSourceHydrated)
    #expect(f.events.value.isEmpty)
    #expect(f.calls("remote") == 0)
  }

  @Test("create clears stale fallback reader route")
  func createClearsStaleFallbackReaderRoute() throws {
    let item = libraryBook("stale-reader-item", "Stale Reader Item", .EPUB)
    let f = InitialFixture(route: .init(
      topLevel: .Library, selectedSource: .GRIMMORY, readerItemId: item.id,
      readerFormat: .PDF, readerFallbackItem: item))
    let state = try f.factory.create()
    #expect(state.selectedSource == .GRIMMORY)
    #expect(state.activeReader == nil)
  }

  @Test("hydrate after initial state runs full app hydration later")
  func hydrateAfterInitialStateRunsFullAppHydrationLater() async throws {
    let f = InitialFixture()
    _ = try f.factory.create()
    try await f.factory.hydrateAfterInitialState()
    let events = f.events.value
    #expect(events.first == "startup")
    #expect(Set(events.dropFirst()) == ["remote", "local", "reader"])
    #expect(events.count == 4)
    #expect(f.calls("startup") == 1)
    #expect(f.calls("remote") == 1)
    #expect(f.calls("local") == 1)
    #expect(f.calls("reader") == 1)
  }

  @Test func addedInvalidPercentageThrowsBeforePublishingInitialState() {
    let f = InitialFixture()
    f.sessions.progressByItemIdFlow.set(["book-1": .init(itemId: "book-1", locatorType: .PERCENT, percent: .nan)])
    #expect(throws: LibraryProgressError.invalidPercentage) { try f.factory.create() }
  }
}

struct AppViewModelTest {
  @Test("shared preferences active route store persists fallback reader item")
  func sharedPreferencesActiveRouteStorePersistsFallbackReaderItem() {
    let suite = "unified_reader_active_route.test.\(UUID().uuidString)"
    defer { UserDefaults(suiteName: suite)?.removePersistentDomain(forName: suite) }
    func store() -> SharedPreferencesAppActiveRouteStore {
      .init(preferences: UserDefaultsStartupPreferences(suiteName: suite))
    }
    let item = libraryBook("downloaded-only-reader", "Downloaded Only Reader", .CBZ).copy {
      $0.remoteFileId = "file-42"
      $0.remoteFileType = "cbz"
      $0.comicMetadata = .init(series: "Downloaded Series", issueTitle: "Issue 42")
    }
    store().save(snapshot: .init(
      topLevel: .Library, selectedSource: item.sourceType, readerItemId: item.id,
      readerFormat: item.format, readerFallbackItem: item))
    let restored = store().restore()
    #expect(restored?.readerItemId == item.id)
    #expect(restored?.readerFallbackItem == item)
  }
}
