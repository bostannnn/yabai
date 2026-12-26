import FeatureReaderCore

/// The dock counts through the last page in reading order. The resume anchor stays on its own page.
struct ComicDockPosition: Hashable, Sendable {
  let spreadIndex: Int
  let indexes: Set<Int>
  let pageCount: Int

  private var last: Int { indexes.max() ?? 0 }
  var position: Float { readerPagePosition(last, pageCount) }
  var percentLabel: String { (try? comicPercentLabel(progress: readerPagePercent(last, pageCount))) ?? "" }
  var positionLabel: String { comicDockPositionLabel(pageIndexes: indexes, pageCount: pageCount) }
  var pageValue: String { comicPagesPositionLabel(pageIndexes: indexes, pageCount: pageCount) }
  var footer: String { "\(pageValue) · \(percentLabel)" }
  var atEnd: Bool { pageCount > 0 && last == pageCount - 1 }
}

extension Array where Element == ComicPageSpread {
  func comicDockPosition(spreadIndex: Int, pageCount: Int) -> ComicDockPosition {
    let indexes = indices.contains(spreadIndex) ? self[spreadIndex].pageIndexes : []
    return .init(spreadIndex: spreadIndex, indexes: Set(indexes), pageCount: pageCount)
  }
}
