import CoreModel
import DataRepository

/// Read-only, covariant view of a typed StateFlow. It reads the original flow directly and owns no task.
public struct RemoteSourceSessionFlow: AsyncSequence, Sendable {
  public typealias Element = (any StoredSourceSession)?
  private let read: @Sendable () -> Element
  private let iterator: @Sendable () -> AsyncIterator
  public var value: Element { read() }
  public init<Session: StoredSourceSession>(_ flow: CurrentValueFlow<Session?>) {
    read = { flow.value }
    iterator = {
      var upstream = flow.makeAsyncIterator()
      return AsyncIterator {
        guard let value = try await upstream.next() else { return nil }
        return .some(value)
      }
    }
  }
  public func makeAsyncIterator() -> AsyncIterator { iterator() }
  public struct AsyncIterator: AsyncIteratorProtocol {
    private let advance: () async throws -> Element?
    fileprivate init(_ advance: @escaping () async throws -> Element?) { self.advance = advance }
    public mutating func next() async throws -> Element? { try await advance() }
  }
}
