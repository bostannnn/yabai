import CoreModel
import SwiftUI
import YabaiUI

/// The pile is one lazy row. Only a change of window inserts or removes jackets.
struct ListsPile: View {
  let row: ListsDrawingRow
  let size: AppListFolderSize
  let width, viewport: CGFloat
  let space: UUID
  let state: ListsScreenState
  let art: ListFolderArt
  @State private var window: Range<Int> = 0..<0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.loopColors) private var colors

  private struct Slot: Identifiable {
    let id: ListFolderKey
    let line, column: Int
    let list: UserList
    let caption: String
  }

  private var slots: [Slot] {
    let start = min(row.cells.count, window.lowerBound * row.columns)
    let end = min(row.cells.count, window.upperBound * row.columns)
    return (start..<end).compactMap { index in
      guard case .Folder(let section, let list, let line, _, _, _, _) = row.cells[index].cell else { return nil }
      return Slot(id: ListFolderKey(list.id, section), line: index / row.columns,
                  column: index % row.columns, list: list, caption: line)
    }
  }

  var body: some View {
    let metrics = size.drawer
    let count = row.lines
    let height = size.height
    let space = space
    let viewport = viewport
    let slides = row.columns == 1
    let sinks = slides && !reduceMotion && !colors.highContrast
    ZStack(alignment: .topLeading) {
      ForEach(slots) { slot in
        if let presentation = state.presentations[slot.list.id] {
          let line = slot.line
          let own = metrics.pitch * CGFloat(line)
          ListFolder(key: slot.id, presentation: presentation, line: slot.caption, size: size, art: art, state: state)
            .equatable()
            .frame(width: width, height: height)
            .overlay {
              if sinks {
                AppListFolderDefaults.shape.fill(AppBookType.coverShadow)
                  .visualEffect { effect, proxy in
                    let scroll = own - proxy.frame(in: .named(space)).minY
                    let depth = metrics.depth(index: line, scrolled: scroll, count: count)
                    return effect.opacity(Double(AppFolderDrawerMetrics.dim(depth: depth)))
                  }.allowsHitTesting(false)
              }
            }
            .visualEffect { effect, proxy in
              let y = proxy.frame(in: .named(space)).minY
              let scroll = own - y
              let depth = slides ? metrics.depth(index: line, scrolled: scroll, count: count) : 0
              let top = slides ? metrics.top(index: line, scrolled: scroll, count: count) : y
              return effect.scaleEffect(sinks ? AppFolderDrawerMetrics.scale(depth: depth) : 1, anchor: .top)
                .offset(y: top - y).opacity(depth > AppFolderDrawerMetrics.hidden ? 0 : 1)
            }
            .modifier(FlightOrigin(key: slot.id, size: size, ids: presentation.folderBooks.map(\.id), viewport: space, line: line, count: count,
                                   slides: slides, sinks: sinks))
            .offset(x: CGFloat(slot.column) * (width + AppListFolderDefaults.gap), y: own)
            .zIndex(Double(line))
        }
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .frame(height: row.height(size), alignment: .topLeading)
    .onGeometryChange(for: Range<Int>.self) { proxy in
      metrics.range(scrolled: -proxy.frame(in: .named(space)).minY, viewport: viewport, count: count, height: height)
    } action: { range in
      var transaction = Transaction()
      transaction.disablesAnimations = true
      withTransaction(transaction) { window = range }
    }
  }
}
