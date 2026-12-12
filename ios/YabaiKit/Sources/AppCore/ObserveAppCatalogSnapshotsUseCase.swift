import CoreCommon
import CoreModel
import DataLocal
import DataRepository
import FeatureReaderCore
import FeatureSettings

public struct ObserveAppCatalogSnapshotsUseCase: Sendable {
  private let settings: any SettingsPreferencesStore
  private let libraries: any LibraryRepository
  private let catalog: any ReadableItemRepository
  private let readiness: any RemoteCatalogReadiness
  private let local: any LocalDocumentDataSource
  private let store: any ReaderSessionStore
  private let assembler: AppLibraryStateAssembler

  public init(
    settingsPreferencesStore: any SettingsPreferencesStore,
    libraryRepository: any LibraryRepository,
    readableItemRepository: any ReadableItemRepository,
    remoteCatalogReadiness: any RemoteCatalogReadiness,
    localDocumentRepository: any LocalDocumentDataSource,
    readerSessionStore: any ReaderSessionStore,
    libraryStateAssembler: AppLibraryStateAssembler
  ) {
    settings = settingsPreferencesStore
    libraries = libraryRepository
    catalog = readableItemRepository
    readiness = remoteCatalogReadiness
    local = localDocumentRepository
    store = readerSessionStore
    assembler = libraryStateAssembler
  }

  public func initialSnapshot() throws -> AppCatalogSnapshot {
    try assembler.buildInitialSnapshot(
      libraries: libraries.getLibraries(), catalogItems: catalog.getItems(),
      importedItems: local.getImportedItems(),
      progressByItemId: store.progressByItemIdFlow.value,
      sessionByItemId: store.sessionByItemIdFlow.value,
      isRemoteCatalogHydrated: readiness.isHydratedFlow.value,
      isLocalCatalogHydrated: local.isHydratedFlow.value,
      themeMode: settings.preferencesFlow.value.themeMode)
  }

  /// Combine the six upstreams once per subscriber. Reader progress is sampled, never subscribed.
  public func observe(scope: TaskScope) -> ModelFlow<AppCatalogSnapshot> {
    ModelFlow {
      AsyncThrowingStream { output in
        let inputs = CatalogInputs(assembler: assembler, store: store, output: output)
        let task = scope.launch {
          do {
            try await withThrowingTaskGroup(of: Void.self) { group in
              group.addTask {
                for try await p in settings.preferencesFlow {
                  try await inputs.receive(.theme(p.themeMode))
                }
              }
              group.addTask {
                for try await v in libraries.observeLibraries() {
                  try await inputs.receive(.libraries(v))
                }
              }
              group.addTask {
                for try await v in catalog.observeItems() { try await inputs.receive(.items(v)) }
              }
              group.addTask {
                for try await v in readiness.isHydratedFlow {
                  try await inputs.receive(.remoteReady(v))
                }
              }
              group.addTask {
                for try await v in local.isHydratedFlow { try await inputs.receive(.localReady(v)) }
              }
              group.addTask {
                for try await v in local.importedItemsFlow { try await inputs.receive(.imports(v)) }
              }
              // Propagate the first failure even when the remaining flows never complete.
              while try await group.next() != nil {}
            }
            try Task.checkCancellation()
            output.finish()
          } catch {
            output.finish(throwing: error)
            throw error
          }
        }
        output.onTermination = { _ in task.cancel() }
      }
    }
  }
}

private enum CatalogEvent: Sendable {
  case theme(ThemeMode)
  case libraries([Library])
  case items([ReadableItem])
  case remoteReady(Bool)
  case localReady(Bool)
  case imports([ReadableItem])
}

private actor CatalogInputs {
  let assembler: AppLibraryStateAssembler
  let store: any ReaderSessionStore
  let output: AsyncThrowingStream<AppCatalogSnapshot, Error>.Continuation
  private var theme: ThemeMode?
  private var libraries: [Library]?
  private var items: [ReadableItem]?
  private var imports: [ReadableItem]?
  private var remoteReady: Bool?
  private var localReady: Bool?
  init(
    assembler: AppLibraryStateAssembler, store: any ReaderSessionStore,
    output: AsyncThrowingStream<AppCatalogSnapshot, Error>.Continuation
  ) {
    self.assembler = assembler
    self.store = store
    self.output = output
  }
  func receive(_ event: CatalogEvent) throws {
    try Task.checkCancellation()
    switch event {
    case .theme(let value): theme = value
    case .libraries(let value): libraries = value
    case .items(let value): items = value
    case .imports(let value): imports = value
    case .remoteReady(let value): remoteReady = value
    case .localReady(let value): localReady = value
    }
    guard let theme, let libraries, let items, let imports, let remoteReady, let localReady else {
      return
    }
    let snapshot = try assembler.buildInitialSnapshot(
      libraries: libraries, catalogItems: items, importedItems: imports,
      progressByItemId: store.progressByItemIdFlow.value,
      sessionByItemId: store.sessionByItemIdFlow.value,
      isRemoteCatalogHydrated: remoteReady, isLocalCatalogHydrated: localReady, themeMode: theme)
    try Task.checkCancellation()
    output.yield(snapshot)
  }
}
