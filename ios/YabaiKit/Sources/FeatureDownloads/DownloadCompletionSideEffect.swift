import CoreModel

public protocol DownloadCompletionSideEffect: Sendable {
  func supports(item: ReadableItem) -> Bool
  func onDownloadCompleted(item: ReadableItem) async throws
}

extension QueuedDownloadItem {
  internal func toReadableItem() throws -> ReadableItem {
    guard let format = FormatType(rawValue: formatName) else {
      throw DownloadError("Unknown FormatType: \(formatName)")
    }
    let metadata = ComicMetadata(
      series: comicSeries, issueTitle: comicIssueTitle, volume: comicVolume,
      issueNumber: comicIssueNumber)
    return ReadableItem(
      id: id, sourceType: sourceType, libraryId: libraryId, remoteId: remoteId,
      isLocalImport: false, remoteFileId: remoteFileId, remoteFileType: remoteFileType,
      title: title,
      format: format, pageCount: pageCount, coverUrl: coverUrl,
      comicMetadata: [comicSeries, comicIssueTitle, comicVolume, comicIssueNumber].contains {
        nonblank($0) != nil
      } ? metadata : nil)
  }
}
