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

struct LibraryViewport: Equatable {
  let id: UUID
  let offset: CGFloat
  let height: CGFloat
}

private struct LibraryRowFrame: Equatable {
  let index: Int
  let frame: CGRect
}

// A lazy child may reappear without a new geometry value. Keep its last
// measurement, registering it only while mounted, independently of its index.
@MainActor private final class LibraryMeasurement {
  var row: LibraryRowFrame?
  var mounted = false
}

struct LibraryMeasure: ViewModifier {
  let index: Int
  let viewport: LibraryViewportTracker
  @State private var measurement = LibraryMeasurement()

  func body(content: Content) -> some View {
    content
      .onGeometryChange(for: LibraryRowFrame.self) { [index] proxy in
        .init(index: index, frame: proxy.frame(in: .named("library-content")))
      } action: { row in
        measurement.row = row
        if measurement.mounted { viewport.update(measurement) }
      }
      .onAppear {
        measurement.mounted = true
        viewport.update(measurement)
      }
      .onDisappear {
        measurement.mounted = false
        viewport.update(measurement)
      }
  }
}

/// A layout can deliver the offset before the rows or vice versa. Publish both
/// together, reusing the ordered frames on offset-only changes.
@MainActor final class LibraryViewportTracker {
  private var rows: [ObjectIdentifier: LibraryRowFrame] = [:]
  private var removals: Set<ObjectIdentifier> = []
  private var frames: [LibraryRowFrame] = []
  private var rowsChanged = false
  private var scheduled = false
  private var attachment = 0
  private var viewportID: UUID?
  private weak var screen: LibraryScreenState?
  private var inset: CGFloat = 0
  private var scale: CGFloat = 1
  var pendingRestore: (LibraryScrollPosition, LibraryRowID, Binding<ScrollPosition>)?
  var headerTitleHeight: CGFloat = 0
  var geometry: LibraryViewport?
  var moving = false
  var dockTravel = LibraryDockTravel()
  var pendingDock: Binding<Bool>?

  func attach(_ state: LibraryScreenState, inset: CGFloat, scale: CGFloat) {
    attachment &+= 1
    scheduled = false
    pendingRestore = nil
    pendingDock = nil
    screen = state
    viewportID = state.viewportID
    self.inset = inset
    self.scale = scale
    schedule()
  }

  func detach(_ state: LibraryScreenState) {
    guard screen === state else { return }
    // A child's onDisappear can precede ours. Flush before committing those
    // removals, while the departing layout still has its first visible row.
    pendingDock = nil
    flush()
    screen = nil
    pendingRestore = nil
    rows.removeAll()
    removals.removeAll()
    frames.removeAll()
    rowsChanged = false
  }

  fileprivate func update(_ measurement: LibraryMeasurement) {
    let id = ObjectIdentifier(measurement)
    if measurement.mounted, let row = measurement.row {
      removals.remove(id)
      guard rows[id] != row else { return }
      rows[id] = row
      rowsChanged = true
    } else {
      guard rows[id] != nil else { return }
      removals.insert(id)
    }
    schedule()
  }

  func schedule(_ state: LibraryScreenState, inset: CGFloat, scale: CGFloat) {
    guard screen === state else { return }
    self.inset = inset
    self.scale = scale
    schedule()
  }

  private func schedule() {
    guard screen != nil, !scheduled else { return }
    scheduled = true
    DispatchQueue.main.async { [weak self, attachment] in
      guard let self, self.attachment == attachment, scheduled else { return }
      if !removals.isEmpty {
        for id in removals { rows.removeValue(forKey: id) }
        removals.removeAll(keepingCapacity: true)
        rowsChanged = true
      }
      flush()
      finishRestore()
    }
  }

  private func flush() {
    guard scheduled else { return }
    scheduled = false
    guard let state = screen, state.viewportID == viewportID else { return }
    if rowsChanged {
      frames = rows.values.sorted { $0.index < $1.index }
      rowsChanged = false
    }
    // A reused scroll view can deliver new rows before its new geometry.
    guard let geometry, geometry.id == viewportID else { return }
    // A native tab bar transition can emit a temporary offset followed by
    // the real one during a single layout pass. React only to the last value.
    if let dock = pendingDock {
      pendingDock = nil
      let hidden = dockTravel.update(offset: geometry.offset, hidden: dock.wrappedValue)
      if hidden != dock.wrappedValue { dock.wrappedValue = hidden }
    }
    let top = max(0, geometry.offset - inset - AppLayout.contentTop)
    let bottom = top + geometry.height
    var visible: [Int] = []
    var firstY: CGFloat = 0
    for row in frames where row.frame.maxY > top && row.frame.minY < bottom {
      if visible.isEmpty { firstY = row.frame.minY }
      visible.append(row.index)
    }
    guard let first = visible.first else { return }
    // Selection may hide both the shelf and heading. Persisting the first visible
    // tile instead of the leading edge would restore past them on the next visit.
    let atHiddenTop = (state.shelvesHidden || state.selectionMode) && state.input.hasTopContent && geometry.offset <= 0
    state.reportViewport(
      position: atHiddenTop ? .init() : .init(index: first, offset: max(0, Int(((top - firstY) * scale).rounded()))),
      visible: visible, scrolling: moving,
      headerTitleVisible: frames.first.flatMap { $0.index == 0 ? $0.frame.minY + headerTitleHeight > top : nil })
  }

  func finishRestore() {
    guard let (pending, row, scroll) = pendingRestore, let screen, screen.viewportID == viewportID,
          !rowsChanged, removals.isEmpty,
          let frame = frames.first(where: { $0.index == pending.index }) else { return }
    pendingRestore = nil
    if pending.offset != 0 {
      scroll.wrappedValue.scrollTo(
        y: frame.frame.minY + CGFloat(pending.offset) / max(1, scale) + inset + AppLayout.contentTop)
    } else if pending.index > 0 {
      // A whole row was asked for: a letter's first book, or the heading after a filter. The top
      // edge is behind the bar, so rest the row under it. Hold the row, not a distance in points:
      // selecting takes the shelf away above it.
      let covered = inset + AppLayout.contentTop, room = (geometry?.height ?? 0) - frame.frame.height
      guard room > covered else { return }
      scroll.wrappedValue.scrollTo(id: row, anchor: UnitPoint(x: 0.5, y: covered / room))
    }
  }
}
