import CoreModel
import Foundation
import YabaiUI

/// A list can occur twice, in Recent and in the main pile.
struct ListFolderKey: Hashable, Sendable {
  let list, section: [UInt16]
  init(_ id: String, _ section: String) {
    list = textKey(id)
    self.section = textKey(section)
  }
}

struct ListFolderPlace: Equatable, Sendable {
  let frame: CGRect
  let scale: CGFloat
  let size: AppListFolderSize

  /// The untransformed slot is in stage coordinates. The pile slides relative
  /// to its own viewport, below the drawer's header.
  init?(slot: CGRect, viewportY: CGFloat, line: Int, count: Int,
        slides: Bool, sinks: Bool, size: AppListFolderSize) {
    let metrics = size.drawer
    let scroll = CGFloat(line) * metrics.pitch - viewportY
    let depth = slides ? metrics.depth(index: line, scrolled: scroll, count: count) : 0
    guard !slot.isEmpty, depth <= AppFolderDrawerMetrics.hidden else { return nil }
    let top = slides ? metrics.top(index: line, scrolled: scroll, count: count) : viewportY
    scale = sinks ? AppFolderDrawerMetrics.scale(depth: depth) : 1
    frame = CGRect(x: slot.midX - slot.width * scale / 2, y: slot.minY + top - viewportY,
                   width: slot.width * scale, height: slot.height * scale)
    self.size = size
  }

  private func placed(_ box: CGRect) -> CGRect {
    CGRect(x: frame.minX + box.minX * scale, y: frame.minY + box.minY * scale,
           width: box.width * scale, height: box.height * scale)
  }

  var name: CGRect { placed(size.name(width: frame.width / scale)) }
  func cover(_ index: Int) -> CGRect {
    let width = frame.width / scale
    var rect = size.cover(index, width: width)
    if !size.overlaps {
      let last = size.cover(AppListFolderDefaults.covers - 1, width: width)
      rect.origin.y += frame.height / scale - AppLayout.inset - last.maxY
    }
    return placed(rect)
  }
}

struct FolderSnapshot {
  let place: ListFolderPlace
  let ids: [String]
}

extension UserListPageState {
  var flightIDs: [String] { coverItems.prefix(AppListFolderDefaults.covers).map(\.id) }
}

struct ListFlightPlan: Sendable {
  let origin: ListFolderKey
  let ids: [String]
  let title: String
  let empty: Bool
  let folder: CGRect
  let covers: [ListFlightCover]
  let name: (from: CGRect, to: CGRect)?
  let nameScale: CGFloat
  let sheetTravel: CGFloat
}

/// Layout callbacks write here, never to observed state. A plan freezes these
/// values before moving the sheet, then Back takes a fresh reading.
@MainActor final class ListPagePlaces {
  var name: CGRect?
  var covers: [[UInt16]: CGRect] = [:]
  var sheetTop: CGFloat?
  var scrolled = false
  var pane: ListPanePlaces?

  func plan(key: ListFolderKey, from folder: FolderSnapshot, inside bounds: CGRect,
            page: UserListPageState) -> ListFlightPlan? {
    let ids = page.flightIDs
    let place = folder.place
    guard ids.elementsEqual(folder.ids, by: textEquals),
          place.frame.intersection(bounds).height >= place.frame.height * 0.3 else { return nil }
    let empty = page.books.isEmpty
    if let pane {
      let covers = pane.flying(from: place, folder: ids)
      return ListFlightPlan(origin: key, ids: ids, title: page.list.name, empty: empty,
                            folder: place.frame, covers: covers, name: nil,
                            nameScale: 1, sheetTravel: pane.sheetWidth)
    }
    guard !scrolled, let name, !name.isEmpty else { return nil }
    let flying = page.coverItems.prefix(AppListFolderDefaults.covers).enumerated().compactMap {
      index, item -> ListFlightCover? in
      guard let end = covers[textKey(item.id)], !end.intersection(bounds).isEmpty,
            let row = page.shown.first(where: { textEquals($0.book.entry.itemId, item.id) }) else { return nil }
      return ListFlightCover(item: item, index: index, from: place.cover(index), to: end,
                             number: row.number, finished: row.book.isFinished && page.list.kind != .Finished)
    }
    return ListFlightPlan(origin: key, ids: ids, title: page.list.name, empty: empty,
      folder: place.frame, covers: flying, name: (place.name, name),
      nameScale: ListFlightPose.folderNameShare * place.scale,
      sheetTravel: max(0, bounds.maxY - (sheetTop ?? bounds.maxY)))
  }
}
