import CoreModel
import Foundation
import YabaiUI

struct ListsDrawerSection: Sendable {
  let id, title: String
  let lists: [UserList]
}

extension ListsCatalog {
  func drawer(columns: Int) throws -> [ListsDrawerSection] {
    let overview = try overview()
    if columns == 1 {
      let lists = overview.pinned + overview.yours + overview.servers.flatMap(\.lists)
      return lists.isEmpty ? [] : [.init(id: "all", title: ListsFilter.All.label(), lists: lists)]
    }
    let yours = overview.pinned.filter { $0.server == nil } + overview.yours
    var sections = [ListsDrawerSection(id: ListsFilter.Yours.key, title: ListsFilter.Yours.label(), lists: yours)]
    for row in overview.servers {
      let pinned = overview.pinned.filter { $0.server?.sourceType == row.filter.sourceType }
      sections.append(.init(id: row.filter.key, title: row.filter.label(), lists: pinned + row.lists))
    }
    return sections.filter { !$0.lists.isEmpty }
  }
}

func rowsIn(_ count: Int, _ columns: Int) -> Int {
  guard count > 0, columns > 0 else { return 0 }
  return (count - 1) / columns + 1
}

typealias DrawerBand = [(section: ListsDrawerSection, width: Int)]

func drawerBands(_ sections: [ListsDrawerSection], columns: Int) -> [DrawerBand] {
  guard columns > 0 else { return [] }
  return stride(from: 0, to: sections.count, by: columns).map { start in
    var band: DrawerBand = sections.dropFirst(start).prefix(columns).map { ($0, 1) }
    for _ in band.count..<columns {
      if let highest = band.indices.max(by: {
        rowsIn(band[$0].section.lists.count, band[$0].width) < rowsIn(band[$1].section.lists.count, band[$1].width)
      }) { band[highest].width += 1 }
    }
    return band
  }
}

func drawerColumns(width: CGFloat) -> Int {
  let gap = AppListFolderDefaults.gap
  return Int(min(3, max(1, (width - 2 * appGutter() + gap) / (AppListFolderDefaults.narrowest + gap))))
}

/// Only overlapping bands need a fixed-height pile. At accessibility sizes the lazy
/// stack measures individual lines, including all lines of every name.
public struct ListsDrawingRow: Identifiable {
  public let id: [UInt16]
  public let firstCellIndex: Int
  public let cells: [ListsCellPresentation]
  let columns: Int
  var isDrawer: Bool { cells.first?.cell.inDrawer == true }
  var lines: Int { rowsIn(cells.count, columns) }
  var top: CGFloat { cells.first?.top ?? 0 }

  static func pack(_ cells: [ListsCellPresentation], columns: Int, overlaps: Bool) throws -> [Self] {
    var result: [Self] = []
    var index = 0
    while index < cells.count {
      let first = index
      let start = cells[first].cell
      var key = try start.key
      index += 1
      if start.inDrawer && overlaps {
        if case .Folder(let section, _, _, _, _, _, _) = start { key = "pile:" + section }
        while index < cells.count && cells[index].cell.inDrawer { index += 1 }
      } else {
        while index < cells.count && !cells[index].cell.startsLine { index += 1 }
      }
      result.append(Self(id: textKey(key), firstCellIndex: first, cells: Array(cells[first..<index]), columns: columns))
    }
    return result
  }

  func height(_ size: AppListFolderSize) -> CGFloat { CGFloat(lines - 1) * size.pitch + size.height }

  // A stored offset measures the line's own slot, independent of how far its
  // drawing has slid. Keep the top padding in the first slot.
  func y(index: Int, offset: Int, size: AppListFolderSize) -> CGFloat {
    let line = isDrawer ? max(0, index - firstCellIndex) / columns : 0
    return (line == 0 ? 0 : top + CGFloat(line) * size.pitch) + CGFloat(offset)
  }

  func position(y: CGFloat, size: AppListFolderSize) -> ListsGridState {
    let line = isDrawer ? Int(min(CGFloat(lines - 1), max(0, (y - top) / size.pitch))) : 0
    let index = firstCellIndex + line * columns
    let distance = y - self.y(index: index, offset: 0, size: size)
    return .init(firstVisibleItemIndex: index, firstVisibleItemScrollOffset: Int(max(0, distance.rounded(.down))))
  }

  func front(y: CGFloat, size: AppListFolderSize) -> Int {
    guard columns == 1, isDrawer, size.overlaps else { return position(y: y, size: size).firstVisibleItemIndex }
    return firstCellIndex + Int(size.drawer.reached(scrolled: y - top, count: lines))
  }

  /// The room under a sliding pile that ends the page: it stops when the last folder lies in front,
  /// with the edges of the ones it covers above it. Nil for one folder and for folders that don't slide.
  func roomBelow(viewport: CGFloat, size: AppListFolderSize) -> CGFloat? {
    guard columns == 1, isDrawer, size.overlaps, lines > 1 else { return nil }
    return viewport - (height(size) - size.drawer.scrolledTo(index: lines - 1))
  }

  func jump(index: Int, size: AppListFolderSize) -> CGFloat {
    let line = max(0, index - firstCellIndex) / columns
    return top + (columns == 1 && size.overlaps ? size.drawer.scrolledTo(index: line) : CGFloat(line) * size.pitch)
  }
}

extension AppListFolderSize {
  var drawer: AppFolderDrawerMetrics { .init(pitch: pitch, edge: AppListFolderDefaults.edge) }
}
