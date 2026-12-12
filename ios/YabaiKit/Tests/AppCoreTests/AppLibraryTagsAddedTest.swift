import AppCore
import CoreCommon
import CoreModel
import FeatureLibrary
import Synchronization
import Testing

private final class TagChoices: LibraryTagChoiceStore {
  let answers = AsyncThrowingStream<ModelOrderedMap<SourceType, LibraryTagSorting>, any Error>.makeStream()
  let writes = Mutex<[(SourceType, [LibraryTagSortChange])]>([])
  let allowWrite = ReaderTestGate()
  let delayedChoice: LibraryTagKind?
  init(delaying choice: LibraryTagKind? = nil) { delayedChoice = choice }
  var sortings: ModelFlow<ModelOrderedMap<SourceType, LibraryTagSorting>> {
    ModelFlow { [answers] in answers.stream }
  }
  func sort(source: SourceType, changes: [LibraryTagSortChange]) async throws {
    try await allowWrite.wait()
    if changes.first?.choice.kind == delayedChoice { try await Task.sleep(for: .milliseconds(30)) }
    writes.withLock { $0.append((source, changes)) }
  }
}

@MainActor
struct AppLibraryTagsAddedTest {
  let item = ReadableItem(
    id: "local:1", sourceType: .LOCAL, libraryId: "local", title: "Berlin", format: .EPUB,
    bookMetadata: BookMetadata(tags: ["Berlin", "History"]))
  let change = LibraryTagSortChange(field: .TAG, name: "Berlin", choice: .init(kind: .PLACE))

  @Test func p1TagWritesKeepLastSortChoice() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = TagChoices(delaying: .PLACE)
    store.allowWrite.open()
    let owner = AppLibraryTagsViewModel(store: store, scope: scope)
    let last = LibraryTagSortChange(field: .TAG, name: change.name, choice: .init(kind: .THEME))
    owner.sort(source: .LOCAL, changes: [change])
    owner.sort(source: .LOCAL, changes: [last])
    try await drainReaderScope(scope)
    let writes = store.writes.withLock { $0.map { $0.1 } }
    #expect(writes == [[change], [last]])
    let stored = LibraryTagSorting().with(writes.flatMap { $0 })
    #expect(stored.choiceOf(.TAG, change.name) == last.choice)
  }

  @Test func loadedOwnerAppliesChangesBeforeStorageAndIgnoresEmptyChanges() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = TagChoices()
    let owner = AppLibraryTagsViewModel(store: store, scope: scope)
    let opened = CurrentValueFlow<SourceType?>(nil)
    func context(_ model: AppLibraryTagsViewModel?) -> LibraryTagSortingContext {
      rememberLibraryTagSortingContext(
        tagsViewModel: model, items: [item], coverImageUrlProvider: { item, _ in item.id },
        onOpenTagSettings: { opened.set($0) })
    }

    #expect(context(nil) === LibraryTagSortingContext.Empty)
    #expect(owner.sortings == nil)
    #expect(await settingsTagsSummary(context: context(owner)) == "Where Filters shows each tag")
    store.answers.continuation.yield([.KAVITA: .init()])
    store.answers.continuation.finish()
    try await owner.observeSortings()
    #expect(owner.sortings == [.KAVITA: .init()])
    let loaded = context(owner)
    #expect(loaded.coverImageUrlProvider(item, .Grid) == item.id)
    loaded.onOpenTagSettings?(.LOCAL)
    #expect(opened.value == .LOCAL)
    #expect(await settingsTagsSummary(context: loaded) == "2 tags to check")
    loaded.onSort(.LOCAL, [])
    #expect(owner.sortings == [.KAVITA: .init()])
    loaded.onSort(.LOCAL, [change])
    #expect(owner.sortings == [.KAVITA: .init(), .LOCAL: LibraryTagSorting().with([change])])
    #expect(store.writes.withLock { $0.isEmpty })
    #expect(await settingsTagsSummary(context: context(owner)) == "1 new tag")
    store.allowWrite.open()
    try await drainReaderScope(scope)
    let write = try persistenceSingle(store.writes.withLock { $0 })
    #expect(write.0 == .LOCAL)
    #expect(write.1 == [change])
  }

  @Test func changesBeforeLoadArePersistedWithoutInventingAnInitialSorting() async throws {
    let scope = TaskScope()
    defer { scope.cancel() }
    let store = TagChoices()
    let owner = AppLibraryTagsViewModel(store: store, scope: scope)
    store.allowWrite.open()
    owner.sort(source: .LOCAL, changes: [change])
    try await drainReaderScope(scope)
    #expect(owner.sortings == nil)
    #expect(store.writes.withLock { $0.count } == 1)
    store.answers.continuation.yield([.LOCAL: LibraryTagSorting().with([change])])
    store.answers.continuation.yield([:])
    store.answers.continuation.finish()
    try await owner.observeSortings()
    #expect(owner.sortings == [:])
  }
}
