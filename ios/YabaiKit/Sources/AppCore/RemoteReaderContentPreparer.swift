import CoreModel
import DataRepository
import FeatureDownloads
import Foundation

public enum RemoteReaderContentPreparationResult: Hashable, Sendable {
  case Ready
  case Failure(SourceProgressSyncFailure)
}

private struct PreparationError: LocalizedError {
  let message: String
  var errorDescription: String? { message }
}

public struct RemoteReaderContentPreparer: Sendable {
  private let sources: [any RemoteItemDownloadDataSource]
  private let connectivity: RemoteSourceConnectivityPolicy

  public init(
    remoteDownloadDataSources: [any RemoteItemDownloadDataSource],
    remoteSourceConnectivityPolicy: RemoteSourceConnectivityPolicy
  ) {
    sources = remoteDownloadDataSources
    connectivity = remoteSourceConnectivityPolicy
  }

  func usesIndexedStorage(_ item: ReadableItem) -> Bool {
    sources.downloadDataSourceFor(item: item) is any IndexedReaderStorage
  }

  // Main.immediate can finish preparation without suspending.
  enum Preparation: Sendable {
    case finished(RemoteReaderContentPreparationResult)
    case pending(any RemoteItemDownloadDataSource)
  }

  func begin(_ item: ReadableItem) -> Preparation {
    let source = item.sourceType
    guard let data = sources.downloadDataSourceFor(item: item) else {
      let error = PreparationError(message: "Offline download is not supported for \(item.title).")
      return .finished(.Failure(.init(sourceType: source, throwable: error)))
    }
    if data.storedDocumentUri(item: item) != nil { return .finished(.Ready) }
    guard connectivity.canAttemptReaderContent(source) else {
      return .finished(
        .Failure(
          .init(
            sourceType: source, throwable: RemoteSourceUnavailableException(sourceType: source))))
    }
    return .pending(data)
  }

  public func prepare(item: ReadableItem) async throws -> RemoteReaderContentPreparationResult {
    try Task.checkCancellation()
    switch begin(item) {
    case .finished(let result): return result
    case .pending(let data): return try await prepare(item, using: data)
    }
  }

  func prepare(_ item: ReadableItem, using data: any RemoteItemDownloadDataSource) async throws
    -> RemoteReaderContentPreparationResult
  {
    try Task.checkCancellation()
    do {
      guard let result = try await data.prepareDocumentForReading(item: item) else {
        throw PreparationError(message: "Unable to prepare \(item.title) for reading.")
      }
      try Task.checkCancellation()
      if result.downloadedFromNetwork { connectivity.recordReaderContentSuccess(item.sourceType) }
      return .Ready
    } catch {
      try Task.checkCancellation()
      if isCancellation(error) { throw CancellationError() }
      connectivity.recordReaderContentFailure(item.sourceType, throwable: error)
      return .Failure(.init(sourceType: item.sourceType, throwable: error))
    }
  }
}
