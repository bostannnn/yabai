import SwiftUI
import YabaiUI

struct LibraryViewport: Equatable {
  let id: UUID
  let offset: CGFloat
  let height: CGFloat
}

struct LibraryRowFrame: Equatable {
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

/// One life of the list's scroll view. The list is built anew when it can be pulled to refresh, and SwiftUI may take the
/// old one away seconds after the new one came. What leaves late has no say any more over what the two share.
@MainActor final class LibraryListMount {
  private(set) var replaced = false

  func takeOver(from other: LibraryListMount?) {
    if other !== self { other?.replaced = true }
    replaced = false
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
  private weak var mount: LibraryListMount?
  private var inset: CGFloat = 0
  private var scale: CGFloat = 1
  var pendingRestore: (LibraryScrollPosition, LibraryRowID, Binding<ScrollPosition>)?
  var foldRows: LibraryFoldRows?
  var geometry: LibraryViewport?
  var moving = false
  var dockTravel = LibraryDockTravel()
  var pendingDock: Binding<Bool>?
  private var dragOver = false

  func dragBegan() {
    dragOver = false
    dockTravel.begin(at: geometry?.offset)
  }

  /// A busy phone delivers the last movement and the lifted finger together. The dock still counts that movement.
  func dragEnded() { dragOver = true }

  func attach(_ state: LibraryScreenState, by list: LibraryListMount? = nil, inset: CGFloat, scale: CGFloat) {
    list?.takeOver(from: mount)
    mount = list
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
    defer {
      if dragOver { dockTravel.begin(at: nil) }
      dragOver = false
    }
    guard let state = screen, !state.isLeaving, state.viewportID == viewportID else { return }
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
    if let foldRows {
      return foldRows.report(frames, geometry: geometry, scale: scale, state: state, moving: moving)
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
    state.reportViewport(
      position: .init(index: first, offset: max(0, Int(((top - firstY) * scale).rounded()))),
      visible: visible, scrolling: moving)
  }

  func finishRestore() {
    guard let (pending, row, scroll) = pendingRestore, let screen, screen.viewportID == viewportID,
          !rowsChanged, removals.isEmpty,
          let frame = frames.first(where: { $0.index == pending.index }) else { return }
    if let rows = foldRows {
      guard rows.heading > 0 else { return }
      pendingRestore = nil
      let y = frame.frame.minY - rows.clearance + CGFloat(pending.offset) / max(1, scale)
      scroll.wrappedValue.scrollTo(y: max(rows.range, y))
      return
    }
    pendingRestore = nil
    if pending.offset != 0 {
      scroll.wrappedValue.scrollTo(
        y: frame.frame.minY + CGFloat(pending.offset) / max(1, scale) + inset + AppLayout.contentTop)
    } else if pending.index > 0 {
      // A whole row was asked for: a letter's first book, or the heading after a filter. The top
      // edge is behind the bar, so rest the row under it. Hold the row, not a distance in points:
      // selecting takes the card away above it.
      let covered = inset + AppLayout.contentTop, room = (geometry?.height ?? 0) - frame.frame.height
      guard room > covered else { return }
      scroll.wrappedValue.scrollTo(id: row, anchor: UnitPoint(x: 0.5, y: covered / room))
    }
  }
}
