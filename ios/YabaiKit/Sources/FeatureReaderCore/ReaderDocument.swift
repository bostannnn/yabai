import CoreModel
import Foundation

public enum ReaderDocumentState: Hashable, Sendable {
  case Loading
  case Ready(URL)
  case Failed(ReaderOpenFailure)
  public var cacheKey: String {
    switch self {
    case .Loading: return "loading"
    case .Ready(let url): return url.absoluteString
    case .Failed(let failure): return "failed:\(failure)"
    }
  }
  public func openingStep(item: ReadableItem) -> ReaderOpeningStep {
    self == .Loading && item.sourceType != .LOCAL ? .Fetching : .Opening
  }
}
/// The producer from rememberReaderDocument; the UI owns attempts and loading-state presentation.
public func readerDocument(
  item: ReadableItem, documentUri: URL?,
  documentUriProvider: (@Sendable (ReadableItem) async throws -> URL?)?
) async throws -> ReaderDocumentState {
  if let documentUri { return .Ready(documentUri) }
  try Task.checkCancellation()
  do {
    let url = try await documentUriProvider?(item)
    try Task.checkCancellation()
    return url.map(ReaderDocumentState.Ready) ?? .Failed(readerFileMissingFailure(item: item))
  } catch is CancellationError { throw CancellationError() } catch {
    try Task.checkCancellation()
    return .Failed(readerOpenFailureOf(error: error, item: item))
  }
}
public func readerFileMissingFailure(item: ReadableItem) -> ReaderOpenFailure {
  item.sourceType == .LOCAL ? .LocalFileGone : .ServerUnreachable(item.sourceType)
}
public func readerOpenFailureOf(error: any Error, item: ReadableItem) -> ReaderOpenFailure {
  let ns = error as NSError
  let cocoaFileOrPermission =
    ns.domain == NSCocoaErrorDomain
    && [
      CocoaError.Code.fileNoSuchFile.rawValue, CocoaError.Code.fileReadNoSuchFile.rawValue,
      CocoaError.Code.fileReadNoPermission.rawValue, CocoaError.Code.fileWriteNoPermission.rawValue,
    ].contains(ns.code)
  let posixFileOrPermission =
    ns.domain == NSPOSIXErrorDomain && [Int(ENOENT), Int(EACCES), Int(EPERM)].contains(ns.code)
  if cocoaFileOrPermission || posixFileOrPermission {
    return item.sourceType == .LOCAL ? .LocalFileGone : .DownloadGone
  }
  let io =
    ns.domain == NSURLErrorDomain || ns.domain == NSPOSIXErrorDomain
    || (ns.domain == NSCocoaErrorDomain
      && ((256...511).contains(ns.code) || (512...767).contains(ns.code)))
  if io && item.sourceType != .LOCAL { return .ServerUnreachable(item.sourceType) }
  return .Unknown
}
