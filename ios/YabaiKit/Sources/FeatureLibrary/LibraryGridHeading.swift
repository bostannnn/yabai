import CoreModel
import Foundation
import YabaiUI

struct LibraryGridHeading: Hashable, Sendable, ModelCopying {
  var title: String
  var count: String?
  var view: LibraryView = .All
  var choices: [LibraryViewChoice] = []
  init(title: String, count: String?, view: LibraryView = .All, choices: [LibraryViewChoice] = []) {
    self.view = view
    self.choices = choices
    self.title = title
    self.count = count
  }
  static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.title) == textKey(rhs.title) && lhs.count.map(textKey) == rhs.count.map(textKey)
      && lhs.view == rhs.view && lhs.choices == rhs.choices
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(title))
    hasher.combine(count.map(textKey))
    hasher.combine(view)
    hasher.combine(choices)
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
struct LibraryViewChoice: Hashable, Sendable {
  let view: LibraryView
  let title: String
  let count: String?
  let selected: Bool
  let enabled: Bool
  let filters: LibraryFilterState
}

func libraryHeadingView(source: SourceType, filters: LibraryFilterState, searchActive: Bool,
                        choosesView: Bool) -> LibraryView {
  searchActive || !choosesView ? .All : filters.libraryView(source)
}

package func libraryViewTitle(_ view: LibraryView, kind: LibraryCatalogKind,
                            libraryTitlesById: ModelStringMap<String>) -> String {
  switch view {
  case .All: kind == .Books ? "All books" : kind == .Comics ? "All comics" : "All titles"
  case .InProgress: "In progress"
  case .NotStarted: "Not started"
  case .OnThisDevice: "On this device"
  case .Library(let id): nonblank(libraryTitlesById[id]) ?? "Library"
  }
}

func libraryGridHeading(
  kind: LibraryCatalogKind, source: SourceType, filters: LibraryFilterState,
  searchActive: Bool, choosesView: Bool, viewCounts: ModelOrderedMap<LibraryView, Int>,
  libraryTitlesById: ModelStringMap<String>, shownCount: Int?, totalCount: Int?, locale: Locale = .current
) -> LibraryGridHeading {
  func title(_ view: LibraryView) -> String {
    libraryViewTitle(view, kind: kind, libraryTitlesById: libraryTitlesById)
  }
  let format = { (value: Int) in libraryIntegerLabel(value, locale: locale) }
  if searchActive { return LibraryGridHeading(title: "Results", count: shownCount.map(format)) }
  if totalCount == 0 { return LibraryGridHeading(title: "All titles", count: nil) }
  let view = libraryHeadingView(source: source, filters: filters, searchActive: searchActive, choosesView: choosesView)
  let whole = view == .All ? totalCount : viewCounts[view]
  let count: String?
  if filters.besides(view).isEmpty {
    count = (view == .All ? whole ?? shownCount : shownCount).map(format)
  } else if let shownCount, let whole, whole > shownCount {
    count = "\(format(shownCount)) of \(format(whole))"
  } else {
    count = shownCount.map(format)
  }
  var heading = LibraryGridHeading(title: title(view), count: count, view: view)
  if choosesView {
    var counts = viewCounts
    if case .Library = view, counts[view] == nil { counts[view] = 0 }
    let ids = counts.keys.compactMap { key -> String? in
      if case .Library(let id) = key { return id }
      return nil
    }.sorted { textLess(rootLower(title(.Library($0))), rootLower(title(.Library($1)))) }
    // A picked library stays checked even when it is the only one left.
    var views = libraryViews(source, libraryIds: ids)
    if case .Library = view, !views.contains(view) { views.append(view) }
    heading.choices = views.map { offered in
      let held = count == nil ? nil : counts[offered]
      return LibraryViewChoice(view: offered, title: title(offered), count: held.map(format),
                               selected: offered == view, enabled: held != 0 || offered == view,
                               filters: filters.withView(offered, source: source))
    }
  }
  return heading
}

func emptyViewCopy(_ view: LibraryView) -> (String, String)? {
  switch view {
  case .All, .Library: nil
  case .InProgress: ("Nothing in progress", "Open a book and read past its first page.")
  case .NotStarted: ("You have started everything", "New books will show here.")
  case .OnThisDevice: ("Nothing on this device yet", "Download a book to read it without a connection.")
  }
}

internal func libraryIntegerLabel(_ count: Int, locale: Locale) -> String {
  let formatter = NumberFormatter()
  formatter.locale = locale
  formatter.numberStyle = .decimal
  formatter.maximumFractionDigits = 0
  return formatter.string(from: NSNumber(value: count)) ?? String(count)
}
