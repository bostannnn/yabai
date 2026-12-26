import CoreModel
import FeatureLibrary
import Foundation
import YabaiUI

/// Captions retain the cell's row context (kind/place) and the search book's containing lists.
/// The screen owner rebuilds them with its cells, never with a selection or drawing update.
public struct ListsCellPresentation {
  public let placed: PlacedListsCell
  public let listLines: ModelStringMap<String>
  public let bookLines: ModelStringMap<String>
  public var cell: ListsCell { placed.cell }
  public var top: CGFloat { placed.top }
  public var bottom: CGFloat { placed.bottom }

  @MainActor init(
    placed: PlacedListsCell, progress: ModelStringMap<ItemProgressSummary>,
    bookLine: (ListsFoundBook) -> String,
    computeCaption: (ListsScreenState.CaptionComputation, () -> String) -> String
  ) {
    self.placed = placed
    if case .Rows(_, let lists, _, _, _, _, _, _) = placed.cell {
      listLines = ModelStringMap(
        lists.map { list in
          (list.id, computeCaption(.row) { placed.cell.lineOf(list, progress) })
        })
    } else {
      listLines = [:]
    }
    if case .Books(let books, _, _, _) = placed.cell {
      bookLines = ModelStringMap(
        books.map { book in
          (book.entry.itemId, bookLine(book))
        })
    } else {
      bookLines = [:]
    }
  }
}

/// The phone design keeps letter headings and jump targets with the cover grid.
/// Slice 21's Kotlin cell builder only adds them in row mode; preserve its pure contract.
func listsCoverGroupCells(_ cells: [PlacedListsCell], page: ListsPlacePage) -> [PlacedListsCell] {
  guard page.choice.view == .Covers else { return cells }
  let firstLetters = ModelStringMap(
    page.groups.compactMap { group -> (String, String)? in
      guard let letter = group.letter, let first = group.lists.first else { return nil }
      return (first.id, letter)
    })
  var result: [PlacedListsCell] = []
  var firstGroup = true
  for var placed in cells {
    if case .Tile("main", let list, _) = placed.cell, let letter = firstLetters[list.id] {
      result.append(
        .init(
          cell: .Letter(letter), top: firstGroup ? .zero : AppLayout.gridGap,
          bottom: AppLayout.headingGap))
      placed.top = .zero
      firstGroup = false
    }
    if !firstGroup, case .Tile("main", let list, let caption) = placed.cell, list.kind == .Finished {
      // The unlettered tail has no heading to break the last row of covers.
      placed.cell = .Tile(section: "finished", list: list, caption: caption)
    }
    result.append(placed)
  }
  return result
}
