import CoreCommon
import CoreModel
import DataLocal
import DataRepository

public struct AppStateHydrator: Sendable {
  private let startup: any AppStartupTasks
  private let remote: any RemoteCatalogHydrator
  private let local: any LocalDocumentHydrator
  private let reader: any ReaderSessionHydrator

  public init(
    appStartupTasks: any AppStartupTasks, remoteCatalogHydrator: any RemoteCatalogHydrator,
    localDocumentHydrator: any LocalDocumentHydrator, readerSessionHydrator: any ReaderSessionHydrator
  ) {
    startup = appStartupTasks
    remote = remoteCatalogHydrator
    local = localDocumentHydrator
    reader = readerSessionHydrator
  }

  @concurrent public func hydrate() async throws {
    try Task.checkCancellation()
    try await startup.initialize()
    try Task.checkCancellation()
    enum Step: CaseIterable { case remote, local, reader }
    typealias Completion = Result<Void, CancellationError>
    try await withThrowingTaskGroup(of: (Step, Completion).self) { group in
      for step in Step.allCases {
        group.addTask {
          do {
            switch step {
            case .remote: try await remote.hydrate()
            case .local: try await local.hydrate()
            case .reader: try await reader.hydrate()
            }
            return (step, .success(()))
          } catch where isCancellation(error) {
            return (step, .failure(CancellationError()))
          }
        }
      }

      // Kotlin async propagates an ordinary failure immediately. A child's own cancellation
      // reaches the parent only at that child's await, after all preceding awaits.
      var finished = [Step: Completion]()
      for step in Step.allCases {
        while finished[step] == nil, let (completed, result) = try await group.next() {
          try Task.checkCancellation()
          finished[completed] = result
        }
        try finished[step]?.get()
      }
    }
    try Task.checkCancellation()
  }
}
