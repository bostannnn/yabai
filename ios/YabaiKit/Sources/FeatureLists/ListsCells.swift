import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

public enum ListsCell: Hashable, Sendable {
  case Places([ListsPair<ListsFilter, Int?>])
  case Tools(ListsPlacePage)
  case Card(UserListUnderWay)
  case Heading(
    id: String, title: String, count: Int?, seeAll: ListsFilter? = nil, seeAllCount: Int = 0)
  case Tile(section: String, list: UserList, caption: String)
  case Strip(ListsServerRow)
  case Rows(
    section: String, lists: [UserList], top: Bool, bottom: Bool, nextCount: Int,
    withKind: Bool = true, withPlace: Bool = false, highlight: String? = nil)
  case Letter(String)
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
      case .Tile(let section, let list, _): return "tile:\(section):\(list.id)"
      case .Strip(let row): return "strip:\(row.filter.key)"
      case .Rows(let section, let lists, _, _, _, _, _, _):
        guard let first = lists.first else { throw ListsError.illegalState("List is empty.") }
        return "rows:\(section):\(first.id)"
      case .Letter(let letter): return "letter:\(letter)"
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
    found: catalog.search(query, filter), caption: { $0.tileCaption(catalog.progressByItemId) })
}

func buildListsCells(
  catalog: ListsCatalog, filter: ListsFilter, page: ListsPlacePage?, underWay: UserListUnderWay?,
  query: String, openFold: ListsFold?, columns: Int, rowColumns: Int,
  found: ListsSearchResult, caption: (UserList) -> String
) throws -> [PlacedListsCell] {
  var cells: [ListsCell] = [.Places(catalog.places)]
  let progress = catalog.progressByItemId
  func chunks<T>(_ values: [T]) throws -> [[T]] {
    guard rowColumns > 0 else {
      throw ListsError.illegalArgument("size must be greater than zero.")
    }
    return stride(from: 0, to: values.count, by: rowColumns).map {
      Array(values[$0..<min($0 + rowColumns, values.count)])
    }
  }
  func rows(
    _ section: String, _ lists: [UserList], _ withKind: Bool = true, _ withPlace: Bool = false,
    _ highlight: String? = nil
  ) throws {
    let lines = try chunks(lists)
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
      try rows("found", found.lists, true, filter == .All, query)
    }
    if !found.books.isEmpty {
      cells.append(
        .Heading(id: "found-books", title: "Books in your lists", count: found.books.count))
      let lines = try chunks(found.books)
      for (i, line) in lines.enumerated() {
        cells.append(
          .Books(
            books: line, top: i == 0, bottom: i == lines.count - 1,
            nextCount: i + 1 < lines.count ? lines[i + 1].count : 0))
      }
    }
  } else if let page {
    cells.append(.Tools(page))
    let asRows = page.choice.view == .Rows
    let withKind = page.choice.kind == .All
    func lists(_ section: String, _ lists: [UserList]) throws {
      if asRows {
        try rows(section, lists, withKind)
      } else {
        cells += lists.map { .Tile(section: section, list: $0, caption: caption($0)) }
      }
    }
    if !page.recent.isEmpty {
      cells.append(.Heading(id: "recent", title: "Recent", count: page.recent.count))
      try lists("recent", page.recent)
    }
    cells.append(.Heading(id: "main", title: page.heading, count: page.count))
    if asRows && page.groups.contains(where: { $0.letter != nil }) {
      for group in page.groups {
        if let letter = group.letter { cells.append(.Letter(letter)) }
        try rows("letter:\(group.letter ?? "null")", group.lists, withKind)
      }
    } else {
      try lists("main", page.groups.flatMap(\.lists))
    }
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
    let overview = try catalog.overview()
    if !overview.pinned.isEmpty {
      cells.append(.Heading(id: "pinned", title: "Pinned", count: overview.pinned.count))
      cells += overview.pinned.map {
        .Tile(section: "pinned", list: $0, caption: $0.placeCaption(progress))
      }
    }
    if !overview.yours.isEmpty {
      let count = catalog.visibleOf(.Yours).count
      cells.append(
        .Heading(
          id: "yours", title: "Your lists", count: count,
          seeAll: overview.yours.count > columns ? .Yours : nil, seeAllCount: count))
      cells += try takeLists(overview.yours, columns).map {
        .Tile(section: "yours", list: $0, caption: caption($0))
      }
    }
    for row in overview.servers {
      cells.append(
        .Heading(
          id: row.filter.key, title: row.filter.label(), count: row.count, seeAll: row.filter,
          seeAllCount: row.count))
      if !row.lists.isEmpty { cells.append(.Strip(row)) }
    }
    if overview.hiddenCount > 0 { cells.append(.Hidden(overview.hiddenCount)) }
  }
  var previous: ListsCell?
  return cells.map { cell in
    defer { previous = cell }
    return PlacedListsCell(cell: cell, top: gapBefore(previous, cell), bottom: gapAfter(cell))
  }
}
private func gapBefore(_ previous: ListsCell?, _ cell: ListsCell) -> CGFloat {
  guard let previous else { return 0 }
  switch previous {
  case .Heading, .Letter: return 0
  default: break
  }
  if case .Rows(_, _, let top, _, _, _, _, _) = cell, !top { return 0 }
  if case .Books(_, let top, _, _) = cell, !top { return 0 }
  if case .Tile = cell, case .Tile = previous { return 0 }
  if case .Places = previous { return AppLayout.gridGap }
  if case .Folds = previous { return AppLayout.headingGap }
  if case .Letter = cell { return AppLayout.gridGap }
  if case .Tile = previous { return AppLayout.sectionGap - AppLayout.gridGap }
  if case .Hidden = cell { return AppLayout.headingGap }
  return AppLayout.sectionGap
}
private func gapAfter(_ cell: ListsCell) -> CGFloat {
  switch cell {
  case .Heading, .Letter: AppLayout.headingGap
  case .Tile: AppLayout.gridGap
  default: 0
  }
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
    case (.Tile(let a0, let a1, let a2), .Tile(let b0, let b1, let b2)):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1) && listsValueEquals(a2, b2)
    case (.Strip(let a0), .Strip(let b0)): return listsValueEquals(a0, b0)
    case (
      .Rows(let a0, let a1, let a2, let a3, let a4, let a5, let a6, let a7),
      .Rows(let b0, let b1, let b2, let b3, let b4, let b5, let b6, let b7)
    ):
      return listsValueEquals(a0, b0) && listsValueEquals(a1, b1) && listsValueEquals(a2, b2)
        && listsValueEquals(a3, b3) && listsValueEquals(a4, b4) && listsValueEquals(a5, b5)
        && listsValueEquals(a6, b6) && listsValueEquals(a7, b7)
    case (.Letter(let a0), .Letter(let b0)): return listsValueEquals(a0, b0)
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
    case .Tile(let a0, let a1, let a2):
      hasher.combine(4)
      hashListsValue(a0, into: &hasher)
      hashListsValue(a1, into: &hasher)
      hashListsValue(a2, into: &hasher)
    case .Strip(let a0):
      hasher.combine(5)
      hashListsValue(a0, into: &hasher)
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
    case .Letter(let a0):
      hasher.combine(7)
      hashListsValue(a0, into: &hasher)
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
