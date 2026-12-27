import CoreModel
import SwiftUI
import YabaiUI

public struct LibraryInProgress: Hashable, Sendable {
  public let count: Int
  public let shown: Bool
  public let filters: LibraryFilterState
}

public func libraryInProgress(
  source: SourceType, filters: LibraryFilterState,
  viewCounts: ModelOrderedMap<LibraryView, Int>, onPile: Int
) -> LibraryInProgress? {
  let shown = filters.libraryView(source) == .InProgress
  let count = viewCounts[.InProgress] ?? onPile
  guard shown || count >= 2 else { return nil }
  return LibraryInProgress(
    count: count, shown: shown, filters: filters.withView(shown ? .All : .InProgress, source: source))
}

let libraryFoldListRow = 1

public func libraryFoldStart(
  saved: LibraryScrollPosition, before: LibraryScrollPosition?, startsUp: Bool
) -> LibraryScrollPosition {
  if saved.index >= libraryFoldListRow { return saved }
  let up = LibraryScrollPosition(index: libraryFoldListRow)
  if let before { return before.index > 0 ? up : LibraryScrollPosition(offset: before.offset) }
  return startsUp ? up : saved
}

/// Only the height of the heading participates in tracking. A pinned frame moves on every scroll.
struct LibraryFoldRows: Equatable {
  let range: CGFloat
  let heading: CGFloat
  let sticky: Bool
  let beside: Bool

  var pinned: CGFloat { sticky ? heading : 0 }
  var clearance: CGFloat { pinned + AppLayout.gridGap }

  @MainActor func report(_ frames: [LibraryRowFrame], geometry: LibraryViewport, scale: CGFloat,
              state: LibraryScreenState, moving: Bool) {
    let y = max(0, geometry.offset)
    let bottom = y + geometry.height
    let epsilon = 0.5 / max(1, scale)
    let window = y + epsilon < range
    let atHeading = y <= range + epsilon || (!sticky && y < range + heading)
    var visible: [Int] = []
    if window { visible.append(0) }
    if atHeading && range < bottom { visible.append(1) }
    var firstCover: LibraryRowFrame?
    for row in frames where row.frame.maxY > y + pinned && row.frame.minY < bottom {
      if firstCover == nil { firstCover = row }
      visible.append(row.index)
    }
    let position: LibraryScrollPosition
    if window {
      position = .init(offset: Int((y * scale).rounded()))
    } else if atHeading || firstCover == nil {
      position = .init(index: 1, offset: max(0, Int(((y - range) * scale).rounded())))
    } else if let firstCover {
      let offset = y + clearance - firstCover.frame.minY
      position = .init(index: firstCover.index, offset: max(0, Int((offset * scale).rounded())))
    } else { return }
    state.reportViewport(position: position, visible: visible, scrolling: moving)
  }
}

struct LibraryFoldList: View {
  let screen: LibraryScreen
  let page: LibraryFoldPage
  let art: LibraryPileArt
  let touch: LibraryPileTouch
  let rows: LibraryFoldRows
  @Binding var heading: CGFloat
  let columns: Int
  let height: CGFloat
  let bottom: CGFloat

  var body: some View {
    let gap = AppLayout.gridGap
    let foot = AppLayout.contentBottom + bottom + AppLayout.iconTouchSize + gap + AppLayout.smallGap
    let room = max(0, height - rows.heading - gap - foot)
    ScrollView {
      LazyVStack(alignment: .leading, spacing: gap, pinnedViews: rows.sticky ? [.sectionHeaders] : []) {
        if !rows.beside {
          LibraryPileWindow(page: page, touch: touch, gap: gap, art: art, state: screen.state)
            .id(LibraryRowID.top)
        }
        Section {
          screen.catalogRows(columns: columns)
            .padding(.horizontal, AppLayout.gutter)
            .frame(minHeight: room, alignment: .top)
        } header: {
          LibraryFoldHeading { screen.catalogHeading }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heading = $0 }
            .id(LibraryRowID.heading)
        }
      }
      .scrollTargetLayout()
      .coordinateSpace(name: "library-content")
      .padding(.bottom, foot)
      .libraryFoldGround(range: rows.range)
    }
    // A release can scroll in this very update, before onChange has copied held into the art.
    .scrollTargetBehavior(LibraryFoldSnap(range: rows.range, held: !rows.beside && screen.state.holdsFold))
    .modifier(LibraryScrollTracking(state: screen.state, viewport: screen.viewport, contentTopInset: 0, rows: rows))
  }
}

struct LibraryFoldOverlays: View {
  let state: LibraryScreenState
  let rows: LibraryFoldRows
  let bottom: CGFloat

  var body: some View {
    let railVisible = (rows.beside || state.listAtTop) && state.railVisible
    ZStack(alignment: .trailing) {
      if railVisible {
        LibraryRail(state: state, letters: state.letters)
          .padding(.top, rows.pinned)
          .padding(.bottom, bottom)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    .overlay(alignment: .bottomTrailing) {
      LibraryBackToTop(state: state, railVisible: railVisible).padding(.bottom, bottom)
    }
  }
}
