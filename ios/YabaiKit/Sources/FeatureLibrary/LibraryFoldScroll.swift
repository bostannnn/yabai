import SwiftUI
import YabaiUI

extension LibraryFoldState {
  func interrupt() { trip &+= 1 }

  func stop() {
    interrupt()
    phase = .idle
  }

  func travel(to y: CGFloat, animated: Bool = true) {
    withAnimation(animated && !reduceMotion ? AppMotion.listFold : nil) { scroll.scrollTo(y: y) }
  }

  package func bringUp(range: CGFloat? = nil) {
    trip &+= 1
    travel(to: range ?? self.range)
  }

  package func open(range: CGFloat? = nil, beside: Bool = false, far: Bool = false) {
    trip &+= 1
    let edge = range ?? self.range
    guard far, !reduceMotion, !beside, !held, offset > edge else {
      travel(to: held ? edge : 0, animated: !(held && far))
      return
    }
    // From afar the list jumps to its stop first. Two animated commands in a row can lose the second.
    let ticket = trip
    travel(to: edge, animated: false)
    DispatchQueue.main.async { [weak self] in
      guard let self, trip == ticket, !held else { return }
      travel(to: 0)
    }
  }
}

/// Only the scroll view observes the binding. The pile sees the bounded offset.
package struct LibraryFoldScroll: ViewModifier {
  @Environment(\.displayScale) private var scale
  let fold: LibraryFoldState
  let range: CGFloat
  let beside: Bool
  let held: Bool
  @State private var mount = LibraryListMount()

  package init(fold: LibraryFoldState, range: CGFloat, beside: Bool, held: Bool) {
    self.fold = fold
    self.range = range
    self.beside = beside
    self.held = held
  }

  private struct Place: Equatable {
    let y: CGFloat
    let beside: Bool
  }

  package func body(content: Content) -> some View {
    content
      .scrollPosition(fold.scrollBinding)
      // The layout is part of the value: back in one column the list reports its place even if it didn't move.
      .onScrollGeometryChange(for: Place.self) { [beside] in Place(y: $0.contentOffset.y, beside: beside) } action: { _, place in
        if !mount.replaced { fold.y = place.y }
        guard !place.beside, !fold.apart, !mount.replaced else { return }
        fold.move(to: place.y)
        if fold.phase == .idle { _ = rest() }
      }
      .onScrollPhaseChange { old, phase in
        guard !mount.replaced else { return }
        if phase == .tracking || (phase == .interacting && old != .tracking) { fold.stop() }
        fold.phase = phase
        if phase == .idle && !rest() && old != .animating { fold.keepPlace() }
      }
      .onChange(of: held, initial: true) { hold() }
      .onAppear {
        mount.takeOver(from: fold.mount)
        fold.mount = mount
      }
      .onDisappear { if !mount.replaced { fold.stop() } }
  }

  private func hold() {
    var reopen = false
    if held != fold.held {
      fold.held = held
      if held { fold.cameUp = !fold.isUp }
      else {
        reopen = fold.cameUp && fold.offset <= range + 0.5 / max(1, scale)
        fold.cameUp = false
      }
    }
    guard !beside, reopen || (held && fold.scrolled < range) else { return }
    // Install the new snap policy first. An explicit command in this update wins.
    fold.trip &+= 1
    let ticket = fold.trip
    DispatchQueue.main.async {
      guard fold.trip == ticket, fold.held == held, fold.range == range else { return }
      if held { fold.bringUp() }
      else { fold.open() }
    }
  }

  /// Whether the list still has to move to a stop.
  private func rest() -> Bool {
    guard !beside, fold.held == held, fold.offset >= 0 else { return false }
    let target = fold.goal(velocity: 0)
    guard abs(fold.scrolled - target) > 0.5 / max(1, scale) else { return false }
    // A native animation can publish geometry just before its phase.
    let ticket = fold.trip
    let offset = fold.offset
    DispatchQueue.main.async {
      guard fold.trip == ticket, fold.phase == .idle, fold.offset == offset,
            fold.held == held, fold.goal(velocity: 0) == target, fold.range == range else { return }
      fold.travel(to: target)
    }
    return true
  }
}
