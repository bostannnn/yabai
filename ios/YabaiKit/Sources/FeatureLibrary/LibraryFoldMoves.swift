import CoreModel
import OSLog
import SwiftUI
import YabaiUI

/// Direction changes need deliberate travel. Ignore bounce, programmatic restoration
/// and layout changes when the glass bar changes the bottom safe area.
struct LibraryDockTravel {
  static let hideDistance: CGFloat = 24
  static let revealDistance: CGFloat = 8
  private var anchor: CGFloat?
  mutating func begin(at offset: CGFloat?) { anchor = offset.map { max(0, $0) } }
  mutating func update(offset: CGFloat, hidden: Bool) -> Bool {
    guard offset > 0 else {
      if anchor != nil { anchor = 0 }
      return false
    }
    guard let anchor else { return hidden }
    if hidden {
      let reveal = anchor - offset >= Self.revealDistance
      self.anchor = reveal ? offset : max(anchor, offset)
      return !reveal
    }
    let hide = offset - anchor >= Self.hideDistance
    self.anchor = hide ? offset : min(anchor, offset)
    return hide
  }
}

extension LibraryScreenState {
  var listStart: LibraryScrollPosition {
    input.foldPage != nil && scrollPosition.index > 0 ? .init(index: 1) : .init()
  }

  var listOffset: Int {
    input.foldPage != nil && scrollPosition.index < leadingCount ? 0 : scrollPosition.offset
  }

  func startPosition(before: LibraryScrollPosition, picks: LibraryContextPicks) -> LibraryScrollPosition {
    // The pile's button is pressed over the pile, so its way back stays there. Any other pick brings the list up.
    defer { backToPile = nil }
    if input.filters == backToPile { return .init() }
    let picked = picks.changedFor(contextKey: input.browseContextKey, filters: input.filters)
    // The old row may no longer exist. Bring the list up even if the deeper restore gives up.
    if picked, input.foldPage != nil, before.index == .zero, input.initialScrollPosition.index >= leadingCount {
      requestScroll(.init(index: libraryFoldListRow))
    }
    // Clearing a query can change the context in the same pass that releases a held list.
    // Do not enqueue a second trip to row one after the books have opened again.
    if input.foldPage?.fold.cameUp == true, !holdsFold, !picked,
       before == .init(index: 1), input.initialScrollPosition.index == 0 { return .init() }
    return libraryStartScrollPosition(saved: input.initialScrollPosition, picksChanged: picked,
      resultsRowIndex: leadingCount - 1, before: input.foldPage == nil ? nil : before)
  }

  var holdsFold: Bool {
    selectionMode || input.addingToList != nil || input.filterListMode != nil || !trimmed(input.searchQuery).isEmpty
  }
}

extension LibraryViewport {
  init(id: UUID, geometry: ScrollGeometry, folding: Bool) {
    // UIRefreshControl adds its own height to the inset while the wheel turns.
    self.init(id: id, offset: geometry.contentOffset.y + (folding ? 0 : geometry.contentInsets.top),
              height: geometry.containerSize.height)
  }
}

struct LibraryScrollTracking: ViewModifier {
  @Environment(\.libraryScrollHidesDock) private var hiddenDock
  @Environment(\.accessibilityReduceMotion) private var reduceMotion
  @Environment(\.displayScale) private var scale
  let state: LibraryScreenState
  let viewport: LibraryViewportTracker
  let contentTopInset: CGFloat
  var rows: LibraryFoldRows? = nil
  @Binding var scroll: ScrollPosition
  @State private var mount = LibraryListMount()
  private var fold: LibraryFoldState? { state.input.foldPage?.fold }

  func body(content: Content) -> some View {
    let viewportID = state.viewportID
    let folding = rows != nil
    content
      .onAppear {
        attach()
        if let page = state.input.foldPage {
          let saved = state.pendingScrollRestore ?? state.scrollPosition
          let start = libraryFoldStart(saved: saved, before: page.fold.started ? saved : nil,
                                       startsUp: page.metrics.startsUp)
          page.fold.started = true
          if start.index < state.leadingCount { place(start) }
          else if state.pendingScrollRestore == nil { restore(start, animated: false) }
        }
      }
      .onChange(of: viewportID) {
        guard !mount.replaced else { return }
        viewport.dockTravel.begin(at: nil)
        hiddenDock?.wrappedValue = false
        attach()
      }
      .onDisappear {
        guard !mount.replaced else { return }
        viewport.dockTravel.begin(at: nil)
        if !state.isLeaving { hiddenDock?.wrappedValue = false }
        viewport.detach(state)
      }
      .onLatest(of: rows) { previous, next in
        viewport.foldRows = next
        viewport.schedule(state, inset: contentTopInset, scale: scale)
        guard let previous, let next, previous.range != next.range || previous.beside != next.beside else { return }
        if let y = viewport.geometry?.offset, !previous.beside, y > 0, y < previous.range {
          let goal = libraryFoldGoal(scrolled: y, range: previous.range, velocity: 0)
          travel(to: state.holdsFold || goal > 0 ? next.range : 0, animated: false)
        } else if state.scrollPosition.index < state.leadingCount {
          place(state.scrollPosition)
        } else if state.pendingScrollRestore == nil {
          restore(state.scrollPosition, animated: false)
        }
      }
      .onScrollGeometryChange(for: LibraryViewport.self) { geometry in
        .init(id: viewportID, geometry: geometry, folding: folding)
      } action: { _, value in
        guard value.id == state.viewportID, !mount.replaced else { return }
        viewport.pendingDock = hiddenDock
        viewport.geometry = value
        viewport.schedule(state, inset: contentTopInset, scale: scale)
      }
      .onScrollPhaseChange { old, phase in
        guard !mount.replaced else { return }
        if phase == .tracking || (phase == .interacting && old != .tracking) {
          viewport.pendingRestore = nil
          viewport.dockTravel.begin(at: viewport.geometry?.offset)
        } else if phase != .interacting {
          viewport.dockTravel.begin(at: nil)
        }
        viewport.moving = phase == .interacting || phase == .decelerating
        viewport.schedule(state, inset: contentTopInset, scale: scale)
      }
      .onLatest(of: state.scrollCommand) { _, command in if let command { execute(command) } }
  }

  private func attach() {
    viewport.foldRows = rows
    viewport.attach(state, by: mount, inset: contentTopInset, scale: scale)
  }

  private func travel(to y: CGFloat, animated: Bool = true) {
    viewport.pendingRestore = nil
    fold?.travel(to: y, animated: animated)
  }

  private func place(_ position: LibraryScrollPosition) {
    guard let rows else { return }
    let offset = CGFloat(position.offset) / max(1, scale)
    if position.index == 1 {
      travel(to: rows.range + offset, animated: false)
    } else {
      let target = state.holdsFold ? rows.range : libraryFoldGoal(scrolled: offset, range: rows.range, velocity: 0)
      travel(to: target, animated: false)
    }
  }

  private func restAtTop() {
    viewport.pendingRestore = nil
    withTransaction(Transaction(animation: nil)) { scroll.scrollTo(edge: .top) }
  }

  private func rowID(_ index: Int) -> LibraryRowID {
    if index == 0 && state.input.foldPage != nil { return .top }
    if index < state.leadingCount { return .heading }
    if let item = state.item(at: index - state.leadingCount) { return .tile(textKey(item.id)) }
    return .placeholder(index - state.leadingCount)
  }

  private func execute(_ command: LibraryScrollCommand) {
    fold?.interrupt()
    if let rows, let fold, command.position.index < state.leadingCount {
      viewport.pendingRestore = nil
      if command.targetsTopEdge {
        fold.open(range: rows.range, beside: rows.beside, far: state.scrollPosition.index > 80)
      } else if command.position == .init(index: 1) { fold.bringUp(range: rows.range) }
      else if command.position == .init() { travel(to: state.holdsFold ? rows.range : 0) }
      else { place(command.position) }
    } else if command.targetsTopEdge {
      Logger(subsystem: "com.example.unifiedreader", category: "library").debug("Library handling scroll to top")
      restAtTop()
    } else {
      restore(command.position, animated: command.animated)
    }
  }

  private func restore(_ position: LibraryScrollPosition, animated: Bool) {
    let id = rowID(position.index)
    viewport.pendingRestore = (position, id, $scroll)
    if animated && !reduceMotion {
      withAnimation(AppMotion.spatial) { scroll.scrollTo(id: id, anchor: .top) }
    } else {
      scroll.scrollTo(id: id, anchor: .top)
    }
    viewport.finishRestore()
  }
}
