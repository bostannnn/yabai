import CoreModel
import Synchronization

public protocol LibraryRepository: Sendable {
  func getLibraries() -> [Library]
  func observeLibraries() -> ModelFlow<[Library]>
}

public protocol ReadableItemRepository: Sendable {
  func getItems() -> [ReadableItem]
  func observeItems() -> ModelFlow<[ReadableItem]>
}

public final class SampleCatalogRepository: LibraryRepository, ReadableItemRepository {
  private let librariesState = RepositoryStateFlow([
    Library(
      id: SourceType.KAVITA.remoteLibraryId("comics"), sourceType: .KAVITA,
      title: "Comics", remoteId: "comics", contentType: .COMICS),
    Library(
      id: SourceType.KAVITA.remoteLibraryId("magazines"), sourceType: .KAVITA,
      title: "Magazines", remoteId: "magazines", contentType: .COMICS),
    Library(
      id: SourceType.GRIMMORY.remoteLibraryId("books"), sourceType: .GRIMMORY,
      title: "Books", remoteId: "books", contentType: .BOOKS),
    Library(id: "local-imports", sourceType: .LOCAL, title: "Local imports"),
  ])
  private let itemsState = RepositoryStateFlow<[ReadableItem]>([])
  public init() {}
  public func getLibraries() -> [Library] { librariesState.value }
  public func observeLibraries() -> ModelFlow<[Library]> { librariesState.flow }
  public func getItems() -> [ReadableItem] { itemsState.value }
  public func observeItems() -> ModelFlow<[ReadableItem]> { itemsState.flow }
}

// StateFlow is hot, conflated, equality-deduplicated and never completes. Each subscriber first
// receives the current value; registration and publication share a lock so changes cannot be lost.
// SampleCatalogRepository has no mutation API in Kotlin either.
public final class RepositoryStateFlow<Value: Equatable & Sendable>: AsyncSequence, Sendable {
  public typealias Element = Value
  public typealias AsyncIterator = ModelFlow<Value>.AsyncIterator
  private struct State {
    var value: Value
    var nextID = 0
    var subscribers: [Int: AsyncThrowingStream<Value, any Error>.Continuation] = [:]
  }
  private let state: Mutex<State>
  init(_ value: Value) { state = Mutex(State(value: value)) }
  public var value: Value { state.withLock { $0.value } }
  func set(_ value: Value) { update { $0 = value } }
  func update(_ transform: (inout Value) -> Void) {
    state.withLock { state in
      let old = state.value
      transform(&state.value)
      guard old != state.value else { return }
      for continuation in state.subscribers.values { continuation.yield(state.value) }
    }
  }
  public func makeAsyncIterator() -> AsyncIterator { flow.makeAsyncIterator() }
  var flow: ModelFlow<Value> {
    ModelFlow { [self] in
      AsyncThrowingStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
        let id = state.withLock { state in
          let id = state.nextID
          state.nextID &+= 1
          state.subscribers[id] = continuation
          continuation.yield(state.value)
          return id
        }
        continuation.onTermination = { [weak self] _ in
          _ = self?.state.withLock { $0.subscribers.removeValue(forKey: id) }
        }
      }
    }
  }
}
