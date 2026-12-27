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
    let picked = picks.changedFor(contextKey: input.browseContextKey, filters: input.filters)
    // Clearing a query can change the context in the same pass that releases a held list.
    // Do not enqueue a second trip to row one after the books have opened again.
    if input.foldPage != nil, foldMoves.cameUp, !holdsFold, !picked,
       before == .init(index: 1), input.initialScrollPosition.index == 0 { return .init() }
    return libraryStartScrollPosition(saved: input.initialScrollPosition, picksChanged: picked,
      resultsRowIndex: leadingCount - 1, before: input.foldPage == nil ? nil : before)
  }

  var holdsFold: Bool {
    selectionMode || input.addingToList != nil || input.filterListMode != nil || !trimmed(input.searchQuery).isEmpty
  }
}

/// Lives with the screen, including while its tab is away. No second scroll position.
@MainActor final class LibraryFoldMoves {
  var cameUp = false
  var started = false
  var phase = ScrollPhase.idle
  var trip = 0

  func stop() {
    trip &+= 1
    phase = .idle
  }

  func hold(_ held: Bool, fold: LibraryFoldState, atFirst: Bool) -> Bool {
    guard held != fold.held else { return false }
    fold.held = held
    if held {
      cameUp = !fold.isUp
      return false
    }
    defer { cameUp = false }
    return cameUp && atFirst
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
  @State private var scroll = ScrollPosition(idType: LibraryRowID.self)
  private var moves: LibraryFoldMoves { state.foldMoves }
  private var fold: LibraryFoldState? { state.input.foldPage?.fold }

  func body(content: Content) -> some View {
    let viewportID = state.viewportID
    let folding = rows != nil
    content.scrollPosition($scroll)
      .onAppear {
        attach()
        if let page = state.input.foldPage {
          let saved = state.pendingScrollRestore ?? state.scrollPosition
          let start = libraryFoldStart(saved: saved, before: moves.started ? saved : nil,
                                       startsUp: page.metrics.startsUp)
          moves.started = true
          hold(state.holdsFold)
          if start.index < state.leadingCount { place(start) }
          else if state.pendingScrollRestore == nil { restore(start, animated: false) }
        }
      }
      .onChange(of: viewportID) {
        viewport.dockTravel.begin(at: nil)
        hiddenDock?.wrappedValue = false
        attach()
      }
      .onDisappear {
        moves.stop()
        viewport.dockTravel.begin(at: nil)
        hiddenDock?.wrappedValue = false
        viewport.detach(state)
      }
      .onChange(of: rows) { previous, next in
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
        guard value.id == state.viewportID else { return }
        if let rows, !rows.beside, let fold {
          fold.move(to: value.offset)
          if moves.phase == .idle { rest() }
        }
        viewport.pendingDock = hiddenDock
        viewport.geometry = value
        viewport.schedule(state, inset: contentTopInset, scale: scale)
      }
      .onScrollPhaseChange { old, phase in
        if phase == .tracking || (phase == .interacting && old != .tracking) {
          moves.stop()
          viewport.pendingRestore = nil
          viewport.dockTravel.begin(at: viewport.geometry?.offset)
        } else if phase != .interacting {
          viewport.dockTravel.begin(at: nil)
        }
        moves.phase = phase
        viewport.moving = phase == .interacting || phase == .decelerating
        viewport.schedule(state, inset: contentTopInset, scale: scale)
        if phase == .idle { rest() }
      }
      .onChange(of: state.holdsFold) { _, held in hold(held) }
      .onChange(of: state.scrollCommand) { _, command in if let command { execute(command) } }
      .onChange(of: state.selectionMode) { _, selecting in
        if !folding, selecting, state.input.header == nil, state.input.hasTopContent,
          state.scrollPosition.index < state.leadingCount { restAtTop() }
      }
  }

  private func attach() {
    moves.stop()
    viewport.foldRows = rows
    viewport.attach(state, inset: contentTopInset, scale: scale)
  }

  private func hold(_ held: Bool) {
    guard let fold, let rows else { return }
    let atFirst = (viewport.geometry?.offset ?? 0) <= rows.range + 0.5 / max(1, scale)
    let reopen = moves.hold(held, fold: fold, atFirst: atFirst)
    guard !rows.beside, reopen || (held && fold.scrolled < rows.range) else { return }
    // Let the scroll view install the new snap policy. A command in the same update
    // (query change, saved row or tab tap) takes precedence over this automatic move.
    moves.trip &+= 1
    let ticket = moves.trip
    DispatchQueue.main.async {
      guard moves.trip == ticket, state.holdsFold == held, fold.held == held else { return }
      if reopen { open() }
      else { bringUp() }
    }
  }

  private func travel(to y: CGFloat, animated: Bool = true) {
    viewport.pendingRestore = nil
    withAnimation(animated && !reduceMotion ? AppMotion.listFold : nil) { scroll.scrollTo(y: y) }
  }

  private func bringUp() { travel(to: rows?.range ?? 0) }

  private func open() {
    guard let fold, let rows else { return }
    let destination = fold.held ? rows.range : 0
    if fold.held && state.scrollPosition.index > 80 {
      travel(to: destination, animated: false)
      return
    }
    guard !reduceMotion, !rows.beside, !fold.held,
          (viewport.geometry?.offset ?? 0) > rows.range else {
      travel(to: destination)
      return
    }
    viewport.pendingRestore = nil
    let ticket = moves.trip
    let finish: @MainActor @Sendable () -> Void = {
      guard moves.trip == ticket, !fold.held else { return }
      travel(to: 0)
    }
    if state.scrollPosition.index > 80 {
      travel(to: rows.range, animated: false)
      DispatchQueue.main.async { finish() }
    } else {
      withAnimation(AppMotion.listFold, completionCriteria: .removed) {
        scroll.scrollTo(y: rows.range)
      } completion: { Task { @MainActor in finish() } }
    }
  }

  private func rest() {
    guard let rows, !rows.beside, let fold, fold.held == state.holdsFold, fold.offset >= 0 else { return }
    let target = fold.goal(velocity: 0)
    guard abs(fold.scrolled - target) > 0.5 / max(1, scale) else { return }
    // A native animation can publish geometry just before its phase. Let it take ownership first.
    let ticket = moves.trip
    let offset = fold.offset
    DispatchQueue.main.async {
      guard moves.trip == ticket, moves.phase == .idle, fold.offset == offset,
            fold.held == state.holdsFold, fold.goal(velocity: 0) == target,
            viewport.foldRows?.range == rows.range else { return }
      travel(to: target)
    }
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
    if index == 0 && state.input.header != nil { return .header }
    if state.input.hasTopContent && index == (state.input.header == nil ? 0 : 1) { return .top }
    if index < state.leadingCount { return .heading }
    if let item = state.item(at: index - state.leadingCount) { return .tile(textKey(item.id)) }
    return .placeholder(index - state.leadingCount)
  }

  private func execute(_ command: LibraryScrollCommand) {
    moves.trip &+= 1
    if let rows, command.position.index < state.leadingCount {
      if command.targetsTopEdge { open() }
      else if command.position == .init(index: 1) { bringUp() }
      else if command.position == .init() { travel(to: state.holdsFold ? rows.range : 0) }
      else { place(command.position) }
    } else if command.targetsTopEdge || (rows == nil && state.shelvesHidden && command.position == .init()) {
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
