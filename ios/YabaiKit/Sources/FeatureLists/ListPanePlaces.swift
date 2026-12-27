import CoreModel
import FeatureLibrary
import SwiftUI
import YabaiUI

/// Owned by the open list, including while its narrow layout is on screen.
@MainActor @Observable final class ListPaneState {
  let page = LibraryFoldPage()
  var hidden = false
  @ObservationIgnored private(set) var applied: ListPileRequest?

  func connect(_ state: UserListPageState, context: LibraryItemActionContext?) {
    page.read = { [weak state] item in
      guard let state, let book = state.book(for: item) else { return }
      state.onOpenBook(book)
    }
    page.details = context?.onOpenItemPage ?? { _ in }
  }

  func load(_ request: ListPileRequest) async {
    guard applied != request else { return }
    let next = await request.build()
    guard !Task.isCancelled else { return }
    page.update(next)
    applied = request
  }
}

extension UserListPageState {
  func book(for item: ReadableItem) -> UserListBook? {
    books.first { book in book.item.map { textEquals($0.id, item.id) } == true }
  }
}

/// Distances from the leading edge, just like SwiftUI's offset and the folder slots.
/// Read the current pile once at departure. A turn doesn't publish layout to the grid.
@MainActor struct ListPanePlaces {
  let pane: ListPaneState
  let origin: CGPoint
  let sheetWidth: CGFloat

  func flying(from source: ListFolderPlace, folder: [String]) -> [ListFlightCover] {
    let page = pane.page
    let metrics = page.metrics
    guard metrics.cover.width > 0, let front = page.front else { return [] }
    let strip = pane.hidden
    let at = metrics.coverAt(strip ? 1 : 0)
    var visible = ModelStringMap<Int>()
    for (index, book) in page.books.enumerated() where page.pile.landing(index) != nil {
      visible[book.item.id] = index
    }
    let targets = paneTargets(folder: folder, visible: visible.keys,
                              front: front.item.id, turned: page.pile.settled != 0, strip: strip)
    return targets.compactMap { pair -> ListFlightCover? in
      guard let index = visible[pair.second], page.books.indices.contains(index),
            let pose = page.pile.landing(index) else { return nil }
      let scale = CGFloat(at.scale) * pose.scale
      let width = metrics.cover.width * scale
      let height = metrics.cover.height * scale
      let x = origin.x + at.centerX + (strip ? 0 : metrics.cover.width * pose.offset)
      let end = CGRect(x: x - width / 2, y: origin.y + at.centerY - height / 2, width: width, height: height)
      return ListFlightCover(itemID: pair.second, index: pair.first, from: source.cover(pair.first), to: end,
                             pileIndex: index, item: page.books[index].item, shade: pose.shade)
    }.sorted { $0.shade < $1.shade }
  }
}
