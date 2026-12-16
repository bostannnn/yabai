import CoreModel
import Foundation
import YabaiUI

struct LibraryGridHeading: Hashable, Sendable, ModelCopying {
  var title: String
  var count: String?
  init(title: String, count: String?) {
    self.title = title
    self.count = count
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title) && lhs.count.map(textKey) == rhs.count.map(textKey)
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(title))
    hasher.combine(count.map(textKey))
  }
}

public enum LibraryCatalogKind: Hashable, Sendable { case Books, Comics, Mixed }
public func libraryCatalogKind(items: [ReadableItem]) -> LibraryCatalogKind {
  var books = false
  var comics = false
  for item in items {
    if item.kind == .BOOK { books = true } else { comics = true }
    if books && comics { return .Mixed }
  }
  return comics ? .Comics : .Books
}
internal func libraryGridHeading(
  kind: LibraryCatalogKind, searchActive: Bool, filtersActive: Bool, shownCount: Int?,
  totalCount: Int?, locale: Locale = .current
) -> LibraryGridHeading {
  let noun =
    switch kind {
    case .Books: "books"
    case .Comics: "comics"
    case .Mixed: "titles"
    }
  let format = { (value: Int) in libraryIntegerLabel(value, locale: locale) }
  if searchActive { return LibraryGridHeading(title: "Results", count: shownCount.map(format)) }
  if filtersActive {
    let count = shownCount.map { shown in
      if let totalCount, totalCount > shown { return "\(format(shown)) of \(format(totalCount))" }
      return format(shown)
    }
    return LibraryGridHeading(title: noun.capitalized, count: count)
  }
  if (totalCount ?? shownCount) == 0 {
    return LibraryGridHeading(title: "All titles", count: nil)
  }
  return LibraryGridHeading(title: "All \(noun)", count: (totalCount ?? shownCount).map(format))
}
internal func libraryIntegerLabel(_ count: Int, locale: Locale) -> String {
  let formatter = NumberFormatter()
  formatter.locale = locale
  formatter.numberStyle = .decimal
  formatter.maximumFractionDigits = 0
  return formatter.string(from: NSNumber(value: count)) ?? String(count)
}
