import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

public enum ListsCell: Hashable, Sendable {
  case Places([ListsPair<ListsFilter, Int?>])
  case Tools(ListsPlacePage)
  case Card(UserListUnderWay)
  case Heading(
    id: String, title: String, count: Int?, columns: Int? = nil, startsLine: Bool = true)
  case Folder(section: String, list: UserList, line: String, index: Int, count: Int, last: Bool, startsLine: Bool = true)
  case Blank(key: String, startsLine: Bool)
  case Rows(
    section: String, lists: [UserList], top: Bool, bottom: Bool, nextCount: Int,
    withKind: Bool = true, withPlace: Bool = false, highlight: String? = nil)
  case Books(books: [ListsFoundBook], top: Bool, bottom: Bool, nextCount: Int)
  case Folds(finished: [UserList], hidden: [UserList])
  case Hidden(Int)
  case NoMatch(String)
  public var key: String {
    get throws {
      switch self {
      case .Places: return "places"
      case .Tools: return "tools"
      case .Card: return "card"
      case .Heading(let id, _, _, _, _): return "heading:\(id)"
      case .Folder(let section, let list, _, _, _, _, _): return "folder:\(section):\(list.id)"
      case .Blank(let key, _): return key
      case .Rows(let section, let lists, _, _, _, _, _, _):
        guard let first = lists.first else { throw ListsError.illegalState("List is empty.") }
        return "rows:\(section):\(first.id)"
      case .Books(let books, _, _, _):
        guard let first = books.first else { throw ListsError.illegalState("List is empty.") }
        return "books:\(first.entry.itemId)"
      case .Folds: return "folds"
      case .Hidden: return "hidden"
      case .NoMatch: return "no-match"
      }
    }
  }
  public func lineOf(_ list: UserList, _ progressByItemId: ModelStringMap<ItemProgressSummary>)
    -> String
  {
    guard case .Rows(_, _, _, _, _, let withKind, let withPlace, _) = self else {
      return list.rowLine(progressByItemId)
    }
    let line = list.rowLine(progressByItemId, withKind: withKind)
    return withPlace
      ? "\(list.server?.sourceType.displayName() ?? "This device") · \(firstCharCase(line,upper: false))"
      : line
  }
}
public struct PlacedListsCell: Hashable, Sendable {
  public var cell: ListsCell
  public var top: CGFloat
  public var bottom: CGFloat
  public init(cell: ListsCell, top: CGFloat, bottom: CGFloat) {
    self.cell = cell
    self.top = top
    self.bottom = bottom
  }
}
public func buildListsCells(
  catalog: ListsCatalog, filter: ListsFilter, page: ListsPlacePage?, underWay: UserListUnderWay?,
  query: String, openFold: ListsFold?, columns: Int, rowColumns: Int
) throws -> [PlacedListsCell] {
  try buildListsCells(
    catalog: catalog, filter: filter, page: page, underWay: underWay, query: query,
    openFold: openFold, columns: columns, rowColumns: rowColumns,
    found: catalog.search(query, filter), line: { $0.folderLine(catalog.progressByItemId, withPlace: $1) })
}

func buildListsCells(
  catalog: ListsCatalog, filter: ListsFilter, page: ListsPlacePage?, underWay: UserListUnderWay?,
  query: String, openFold: ListsFold?, columns: Int, rowColumns: Int,
  found: ListsSearchResult, line: (UserList, Bool) -> String
) throws -> [PlacedListsCell] {
  var cells: [ListsCell] = [.Places(catalog.places)]
  guard columns > 0 else { throw ListsError.illegalArgument("Columns must be positive.") }
  func folders(_ band: DrawerBand, withPlace: Bool) {
    let lines = band.map { rowsIn($0.section.lists.count, $0.width) }.max() ?? 0
    for row in 0..<lines {
      var column = 0
      for (section, width) in band {
        for across in 0..<width {
          let index = row * width + across
          if section.lists.indices.contains(index) {
            let list = section.lists[index]
            cells.append(.Folder(section: section.id, list: list, line: line(list, withPlace),
                                 index: index, count: section.lists.count, last: row == lines - 1, startsLine: column == 0))
          } else {
            cells.append(.Blank(key: "blank:\(section.id):\(index)", startsLine: column == 0))
          }
          column += 1
        }
      }
    }
  }
  func chunks<T>(_ values: [T], _ size: Int) throws -> [[T]] {
    guard size > 0 else {
      throw ListsError.illegalArgument("size must be greater than zero.")
    }
    return stride(from: 0, to: values.count, by: size).map {
      Array(values[$0..<min($0 + size, values.count)])
    }
  }
  func rows(
    _ section: String, _ lists: [UserList], _ withKind: Bool = true, _ withPlace: Bool = false,
    _ highlight: String? = nil, across: Int? = nil
  ) throws {
    let lines = try chunks(lists, across ?? rowColumns)
    for (i, line) in lines.enumerated() {
      cells.append(
        .Rows(
          section: section, lists: line, top: i == 0, bottom: i == lines.count - 1,
          nextCount: i + 1 < lines.count ? lines[i + 1].count : 0, withKind: withKind,
          withPlace: withPlace, highlight: highlight))
    }
  }
  if !query.isEmpty {
    if found.lists.isEmpty && found.books.isEmpty { cells.append(.NoMatch(query)) }
    if !found.lists.isEmpty {
      cells.append(.Heading(id: "found-lists", title: "Lists", count: found.lists.count))
      try rows("found", found.lists, true, true, query, across: columns)
    }
    if !found.books.isEmpty {
      cells.append(
        .Heading(id: "found-books", title: "Books in your lists", count: found.books.count))
      let lines = try chunks(found.books, min(columns, 2))
      for (i, line) in lines.enumerated() {
        cells.append(
          .Books(
            books: line, top: i == 0, bottom: i == lines.count - 1,
            nextCount: i + 1 < lines.count ? lines[i + 1].count : 0))
      }
    }
  } else if let page {
    cells.append(.Tools(page))
    let withKind = page.choice.kind == .All
    func section(_ id: String, _ title: String, _ lists: [UserList]) {
      guard !lists.isEmpty else { return }
      cells.append(.Heading(id: id, title: title, count: lists.count))
      folders([(.init(id: id, title: title, lists: lists), columns)], withPlace: false)
    }
    section("recent", "Recent", page.recent)
    section("main", page.heading, page.groups.flatMap(\.lists))
    if !page.finished.isEmpty || !page.hidden.isEmpty {
      cells.append(.Folds(finished: page.finished, hidden: page.hidden))
      switch openFold {
      case .Finished: try rows("finished", page.finished, withKind)
      case .Hidden: try rows("hidden", page.hidden, withKind)
      case nil: break
      }
    }
  } else {
    if let underWay { cells.append(.Card(underWay)) }
    for band in drawerBands(try catalog.drawer(columns: columns), columns: columns) {
      if columns > 1 {
        for (index, item) in band.enumerated() {
          cells.append(.Heading(id: item.section.id, title: item.section.title, count: item.section.lists.count,
                                columns: item.width, startsLine: index == 0))
        }
      }
      folders(band, withPlace: columns == 1)
    }
    let hiddenCount = catalog.listsOf(.All).count(where: catalog.isLeftOut)
    if hiddenCount > 0 { cells.append(.Hidden(hiddenCount)) }
  }
  // The labels and rows of a search carry their own room, as in the Library.
  if !query.isEmpty { return cells.map { PlacedListsCell(cell: $0, top: 0, bottom: 0) } }
  var previous: ListsCell?
  var above: CGFloat = 0
  return cells.map { cell in
    if cell.startsLine { above = gapBefore(previous, cell) }
    defer { previous = cell }
    return PlacedListsCell(cell: cell, top: above, bottom: cell.isHeading ? AppLayout.headingGap : 0)
  }
}
extension ListsCell {
  var startsLine: Bool {
    switch self {
    case .Heading(_, _, _, _, let first), .Folder(_, _, _, _, _, _, let first), .Blank(_, let first): first
    default: true
    }
  }
  var isHeading: Bool { if case .Heading = self { true } else { false } }
  var inDrawer: Bool { switch self { case .Folder, .Blank: true; default: false } }
}

private func gapBefore(_ previous: ListsCell?, _ cell: ListsCell) -> CGFloat {
  guard let previous, !previous.isHeading else { return 0 }
  if case .Rows(_, _, let top, _, _, _, _, _) = cell, !top { return 0 }
  if case .Books(_, let top, _, _) = cell, !top { return 0 }
  if cell.inDrawer && previous.inDrawer { return 0 }
  if case .Places = previous { return AppLayout.gridGap }
  if case .Card = previous { return AppLayout.gridGap }
  if case .Folds = previous { return AppLayout.headingGap }
  if case .Hidden = cell { return AppLayout.headingGap }
  return AppLayout.sectionGap
}

extension ListsCell {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    switch (lhs, rhs) {
    case (.Places(let a0), .Places(let b0)): return listsValueEquals(a0, b0)
    case (.Tools(let a0), .Tools(let b0)): return listsValueEquals(a0, b0)
    case (.Card(let a0), .Card(let b0)): return listsValueEquals(a0, b0)
    case (
      .Heading(let a0, let a1, let a2, let a3, let a4),
      .Heading(let b0, let b1, let b2, let b3, let b4)
    ):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1) && listsValueEquals(a2, b2)
        && listsValueEquals(a3, b3) && listsValueEquals(a4, b4)
    case (.Folder(let a, let b, let c, let d, let e, let f, let g),
          .Folder(let x, let y, let z, let i, let j, let k, let l)):
      return textEquals(a, x) && b == y && textEquals(c, z) && d == i && e == j && f == k && g == l
    case (.Blank(let a, let b), .Blank(let x, let y)): return textEquals(a, x) && b == y
    case (
      .Rows(let a0, let a1, let a2, let a3, let a4, let a5, let a6, let a7),
      .Rows(let b0, let b1, let b2, let b3, let b4, let b5, let b6, let b7)
    ):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1) && listsValueEquals(a2, b2)
        && listsValueEquals(a3, b3) && listsValueEquals(a4, b4) && listsValueEquals(a5, b5)
        && listsValueEquals(a6, b6) && listsValueEquals(a7, b7)
    case (.Books(let a0, let a1, let a2, let a3), .Books(let b0, let b1, let b2, let b3)):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1) && listsValueEquals(a2, b2)
        && listsValueEquals(a3, b3)
    case (.Folds(let a0, let a1), .Folds(let b0, let b1)):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1)
    case (.Hidden(let a0), .Hidden(let b0)): return listsValueEquals(a0, b0)
    case (.NoMatch(let a0), .NoMatch(let b0)): return listsValueEquals(a0, b0)
    default: return false
    }
  }
  public func hash(into hasher: inout Hasher) {
    switch self {
    case .Places(let a0):
      hasher.combine(0)
      hashListsValue(a0, into: &hasher)
    case .Tools(let a0):
      hasher.combine(1)
      hashListsValue(a0, into: &hasher)
    case .Card(let a0):
      hasher.combine(2)
      hashListsValue(a0, into: &hasher)
    case .Heading(let a0, let a1, let a2, let a3, let a4):
      hasher.combine(3)
      hashListsValue(a0, into: &hasher)
      hashListsValue(a1, into: &hasher)
      hashListsValue(a2, into: &hasher)
      hashListsValue(a3, into: &hasher)
      hashListsValue(a4, into: &hasher)
    case .Folder(let section, let list, let line, let index, let count, let last, let starts):
      hasher.combine(4)
      hasher.combine(textKey(section))
      hasher.combine(list)
      hasher.combine(textKey(line))
      hasher.combine(index)
      hasher.combine(count)
      hasher.combine(last)
      hasher.combine(starts)
    case .Blank(let key, let starts):
      hasher.combine(5)
      hasher.combine(textKey(key))
      hasher.combine(starts)
    case .Rows(let a0, let a1, let a2, let a3, let a4, let a5, let a6, let a7):
      hasher.combine(6)
      hashListsValue(a0, into: &hasher)
      hashListsValue(a1, into: &hasher)
      hashListsValue(a2, into: &hasher)
      hashListsValue(a3, into: &hasher)
      hashListsValue(a4, into: &hasher)
      hashListsValue(a5, into: &hasher)
      hashListsValue(a6, into: &hasher)
      hashListsValue(a7, into: &hasher)
    case .Books(let a0, let a1, let a2, let a3):
      hasher.combine(8)
      hashListsValue(a0, into: &hasher)
      hashListsValue(a1, into: &hasher)
      hashListsValue(a2, into: &hasher)
      hashListsValue(a3, into: &hasher)
    case .Folds(let a0, let a1):
      hasher.combine(9)
      hashListsValue(a0, into: &hasher)
      hashListsValue(a1, into: &hasher)
    case .Hidden(let a0):
      hasher.combine(10)
      hashListsValue(a0, into: &hasher)
    case .NoMatch(let a0):
      hasher.combine(11)
      hashListsValue(a0, into: &hasher)
    }
  }
}
