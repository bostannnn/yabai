import CoreCommon
import CoreModel
import FeatureReaderCore
import FeatureReaderPreferences
import Foundation

public let ComicPagesPanelTag = "comic-pages-panel"
public let ComicPagesCurrentTag = "comic-pages-current"
public let PagesGridColumns = 3
public func comicPagesSubtitle(issueLabel: String, pageCount: Int) -> String {
  [nonblank(trimmed(issueLabel)), pageCount == 1 ? "1 page" : "\(pageCount) pages"].compactMap {
    $0
  }.joined(separator: " · ")
}
public func comicPagesPositionLabel(pageIndexes: Set<Int>, pageCount: Int) -> String {
  let sorted = pageIndexes.filter { $0 >= 0 && $0 < pageCount }.sorted()
  guard let first = sorted.first, let last = sorted.last else { return "\(pageCount) pages" }
  return sorted.count == 1
    ? "Page \(first+1) of \(pageCount)" : "Pages \(first+1)–\(last+1) of \(pageCount)"
}
public func comicDockPositionLabel(pageIndexes: Set<Int>, pageCount: Int) -> String {
  let sorted = pageIndexes.filter { $0 >= 0 && $0 < pageCount }.sorted()
  guard let first = sorted.first, let last = sorted.last else { return "\(pageCount)" }
  return sorted.count == 1 ? "\(first+1) / \(pageCount)" : "\(first+1)–\(last+1) / \(pageCount)"
}
public func comicPercentLabel(progress: Float) throws -> String {
  "\(try comicRoundToInt(clamped(progress,0,1)*100))%"
}
// Math.round(Float): ties toward positive infinity, Int32 saturation, NaN throws in roundToInt.
func comicRoundToInt(_ value: Float) throws -> Int { try comicRoundToInt(Double(value)) }
func comicRoundToInt(_ value: Double) throws -> Int {
  guard !value.isNaN else { throw ReaderGeometryError.notANumber }
  return Int(clamped(floor(value + 0.5), Double(Int32.min), Double(Int32.max)))
}
