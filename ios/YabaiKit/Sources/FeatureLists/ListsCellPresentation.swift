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
