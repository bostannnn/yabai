import CoreModel
import Foundation

extension ModelStringMap where Value == Int {
  internal func pageCountOf(item: ReadableItem) -> Int? { self[item.id] ?? item.libraryPageCount() }
}
internal func libraryLengthLabel(pageCount: Int?, seriesCount: String?, locale: Locale = .current)
  -> String?
{
  guard let pageCount else { return nil }
  let pages = pageCount == 1 ? "1 page" : "\(libraryIntegerLabel(pageCount, locale: locale)) pages"
  return [pages, seriesCount].compactMap { $0 }.joined(separator: " · ")
}
