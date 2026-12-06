/// A cold, repeatable AsyncSequence adapter for Kotlin Flow contracts. Each iterator gets its own
/// upstream stream. The stream factory does not start detached work; producers use the caller's scope.
public struct ModelFlow<Element: Sendable>: AsyncSequence, Sendable {
  public typealias Failure = any Error
  public typealias AsyncIterator = AsyncThrowingStream<Element, any Error>.Iterator
  private let makeStream: @Sendable () -> AsyncThrowingStream<Element, any Error>

  public init(_ makeStream: @escaping @Sendable () -> AsyncThrowingStream<Element, any Error>) {
    self.makeStream = makeStream
  }

  public func makeAsyncIterator() -> AsyncIterator { makeStream().makeAsyncIterator() }
}
