public enum ReaderChrome: String, Hashable, Sendable { case Immersive, Standard }
public struct ReaderNavigationActions: Sendable {
  public var onRequestNextInSeries: @MainActor @Sendable () -> Void
  public var onRequestCompletion: @MainActor @Sendable () -> Void
  public var onChooseFile: (@MainActor @Sendable () -> Void)?
  public var onReconnect: (@MainActor @Sendable () -> Void)?
  public var currentOpenMode: ReaderOpenMode
  public var readerWorkCoordinator: ReaderWorkCoordinator?
  public init(
    onRequestNextInSeries: @escaping @MainActor @Sendable () -> Void = {},
    onRequestCompletion: @escaping @MainActor @Sendable () -> Void = {},
    onChooseFile: (@MainActor @Sendable () -> Void)? = nil,
    onReconnect: (@MainActor @Sendable () -> Void)? = nil,
    currentOpenMode: ReaderOpenMode = .Default, readerWorkCoordinator: ReaderWorkCoordinator? = nil
  ) {
    self.onRequestNextInSeries = onRequestNextInSeries
    self.onRequestCompletion = onRequestCompletion
    self.onChooseFile = onChooseFile
    self.onReconnect = onReconnect
    self.currentOpenMode = currentOpenMode
    self.readerWorkCoordinator = readerWorkCoordinator
  }
}
