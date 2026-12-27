import SwiftUI
import YabaiUI

/// Geometry is bookkeeping, not view state. Row origins are relative to the padded
/// content, so they don't change during a scroll. Publish the exact offset at rest.
@MainActor final class ListsScroll {
  let content = UUID()
  let viewport = UUID()
  private var frames: [[UInt16]: CGRect] = [:]
  private var pending: (index: Int, distance: CGFloat)?
  private var top: CGFloat = 0
  private var moving = false
  private var ready = false

  func measure(_ frame: CGRect, row: ListsDrawingRow, position: Binding<ScrollPosition>) {
    frames[row.id] = frame
    if let pending, pending.index == row.firstCellIndex {
      self.pending = nil
      position.wrappedValue.scrollTo(y: frame.minY + pending.distance)
    }
  }

  func forget(_ row: ListsDrawingRow) {
    frames[row.id] = nil
  }

  func reset(_ position: Binding<ScrollPosition>) {
    pending = nil
    top = 0
    position.wrappedValue.scrollTo(edge: .top)
  }

  func restore(_ state: ListsScreenState, size: AppListFolderSize, position: Binding<ScrollPosition>) {
    ready = true
    let saved = state.route.gridState
    let index = saved.firstVisibleItemIndex
    let offset = saved.firstVisibleItemScrollOffset
    guard index > 0 || offset > 0 else { return }
    guard state.cells.indices.contains(index),
          let row = state.rows.last(where: { $0.firstCellIndex <= index }) else { return }
    seek(row, distance: row.y(index: index, offset: offset, size: size), position: position)
  }

  func seek(_ row: ListsDrawingRow, distance: CGFloat, position: Binding<ScrollPosition>) {
    let index = row.firstCellIndex
    pending = nil
    if let frame = frames[row.id] {
      position.wrappedValue.scrollTo(y: frame.minY + distance)
    } else {
      pending = (index, distance)
      position.wrappedValue.scrollTo(id: index, anchor: .top)
    }
  }

  func phase(_ phase: ScrollPhase, state: ListsScreenState, size: AppListFolderSize) {
    moving = phase != .idle
    if phase == .interacting { pending = nil }
    if !moving { save(state, size: size) }
  }

  func scroll(_ y: CGFloat, state: ListsScreenState, size: AppListFolderSize) {
    top = y
    guard ready, pending == nil else { return }
    if !moving { save(state, size: size) }
    else if let (row, distance) = current(state) {
      state.updateLetter(front: row.front(y: distance, size: size))
      if state.route.openListId == nil, state.route.scrolled != (y > 0) { state.route.scrolled = y > 0 }
    }
  }

  private func current(_ state: ListsScreenState) -> (ListsDrawingRow, CGFloat)? {
    guard let row = state.rows.first(where: { (frames[$0.id]?.maxY ?? -.infinity) > top }),
          let frame = frames[row.id] else { return nil }
    return (row, top - frame.minY)
  }

  func save(_ state: ListsScreenState, size: AppListFolderSize) {
    guard ready, pending == nil else { return }
    if top <= 0 { state.reportScroll(index: 0, offset: 0); return }
    guard let (row, distance) = current(state) else { return }
    let saved = row.position(y: distance, size: size)
    state.reportScroll(index: saved.firstVisibleItemIndex, offset: saved.firstVisibleItemScrollOffset,
                       front: row.front(y: distance, size: size))
  }
}
