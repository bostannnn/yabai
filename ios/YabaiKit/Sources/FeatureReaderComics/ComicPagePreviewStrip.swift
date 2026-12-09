import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let PreviewOptions = ComicPagePreviewOptions.strip
public let PreviewPrefetchRadius = 6
public let PreviewUnavailableRetryDelayMillis: Int64 = 300
public let ComicPagePreviewStripTag = "comic-page-preview-strip"
public func previewPageWidth(
  spreadPage: ComicSpreadPage, result: ComicPagePreviewResult?, previewHeight: Float
) -> Float {
  let ratio: Float?
  if let m = spreadPage.metadata, m.height > 0 {
    ratio = Float(m.width) / Float(m.height)
  } else if let i = result?.image, i.height > 0 {
    ratio = Float(i.width) / Float(i.height)
  } else {
    ratio = nil
  }
  let maxRatio: Float =
    ratio.map { $0 >= ComicPageMetadata.DefaultWidePageAspectRatioThreshold } == true ? 2.4 : 1.4
  return min(max(previewHeight * (ratio ?? (2 / 3)), previewHeight * 0.4), previewHeight * maxRatio)
}
public func comicSpreadPreviewStateKey(spread: ComicPageSpread) -> String {
  "\(spread.id):\(comicSpreadPageSignature(spread: spread))"
}
public func comicSpreadPageSignature(spread: ComicPageSpread) -> String {
  spread.pages.map { "\($0.spec.id):\($0.spec.pageIndex):\($0.segment.idSuffix)" }.joined(
    separator: "|")
}
public func previewItemWidth(
  spread: ComicPageSpread, previewResults: ModelStringMap<ComicPagePreviewResult>,
  previewHeight: Float
) -> Float {
  spread.pages.reduce(Float(0)) {
    $0
      + previewPageWidth(
        spreadPage: $1, result: previewResults[$1.spec.id], previewHeight: previewHeight)
  } + 4 * Float(max(0, spread.pages.count - 1))
}
extension ComicPageSpread {
  public func previewLabel() throws -> String {
    let indexes = Set(pageIndexes).sorted()
    guard let first = indexes.first, let last = indexes.last else {
      throw ComicReaderError.invalidArgument("A spread must contain a page index")
    }
    return indexes.count == 1 ? "\(first+1)" : "\(first+1)–\(last+1)"
  }
}
extension Array where Element == ComicPageSpec {
  public func previewPrefetchWindow(currentPage: Int) -> [ComicPageSpec] {
    guard !isEmpty else { return [] }
    let safe = clamped(currentPage, 0, count - 1)
    return Array(
      self[
        Swift.max(
          0, safe - PreviewPrefetchRadius)...Swift.min(count - 1, safe + PreviewPrefetchRadius)])
  }
}
public struct LoadedPreviewPage: Hashable, Sendable {
  public var pageId: String
  public var result: ComicPagePreviewResult
}
@concurrent public func loadSpreadPreviewPages(
  item: ReadableItem, spread: ComicPageSpread, pageSource: any ComicPageSource,
  readerWorkCoordinator: ReaderWorkCoordinator? = nil
) async throws -> [LoadedPreviewPage] {
  let pages = distinctBy(spread.pages.map(\.spec)) { textKey($0.id) }
  let result = try await withThrowingTaskGroup(of: (Int, LoadedPreviewPage).self) { group in
    for (index, page) in pages.enumerated() {
      group.addTask {
        try await readerWorkCoordinator?.awaitReaderBestEffortWorkAllowed()
        return (
          index,
          LoadedPreviewPage(
            pageId: page.id,
            result: try await pageSource.loadPagePreview(
              item: item, page: page, options: PreviewOptions))
        )
      }
    }
    var result: [(Int, LoadedPreviewPage)] = []
    for try await value in group { result.append(value) }
    return result.sorted { $0.0 < $1.0 }.map(\.1)
  }
  try Task.checkCancellation()
  return result
}
