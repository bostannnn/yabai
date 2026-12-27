import CoreModel
import SwiftUI

extension EnvironmentValues {
  @Entry var listFlight: ListFlight?
  @Entry var listPageInsets = EdgeInsets()
  @Entry var listPagePlaces: ListPagePlaces?
}

@MainActor @Observable package final class ListFlight {
  package init() {}
  enum Focus: Equatable { case name, folder(ListFolderKey) }

  struct Spring: Equatable {
    let id = UUID()
    let opening: Bool
    let speed: CGFloat
    var stiffness: Double { opening ? 78 : 125 }

    func animation(from progress: CGFloat) -> Animation {
      let distance = (opening ? 1 : 0) - progress
      let velocity = distance == 0 ? 0 : speed / distance
      return .interpolatingSpring(mass: 1, stiffness: stiffness, damping: 2 * sqrt(stiffness),
                                  initialVelocity: Double(velocity))
    }
  }

  let space = UUID()
  @ObservationIgnored var bounds = CGRect.zero
  @ObservationIgnored var images: [ListFolderKey: ListFolderImages] = [:]
  @ObservationIgnored var folders: [ListFolderKey: ListFolderPlace] = [:]
  @ObservationIgnored private var tapped: (ListFolderKey, ListFolderPlace?)?
  @ObservationIgnored private var source: ListFolderKey?
  @ObservationIgnored private var queued: UserListPageState?
  @ObservationIgnored private var start: ListFolderPlace?
  // SwiftUI assigns the target immediately. If a gesture interrupts a spring,
  // grab the page window's presentation value, not that future endpoint.
  @ObservationIgnored var presentedProgress: CGFloat?
  @ObservationIgnored private var dragStart: CGFloat?
  @ObservationIgnored private var releaseSpeed: CGFloat = 0

  private(set) var page = ListPagePlaces()
  private(set) var shown: UserListPageState?
  private(set) var isFlying = false
  private(set) var plan: ListFlightPlan?
  private(set) var progress: CGFloat = 0
  private(set) var focus: Focus?
  private(set) var ready = false
  private(set) var measuring = false
  private(set) var spring: Spring?

  func layoutChanged() {
    guard measuring, !ready else { return }
    if let pane = page.pane {
      if pane.pane.applied != nil { ready = true }
    } else if page.name != nil, page.sheetTop != nil {
      ready = true
    }
  }

  @ObservationIgnored var clock: CGFloat = 0
  private var reachesClock = false
  var colorAtTop = false
  package var colorUnderClock: Bool { shown != nil && colorAtTop && (!isFlying || reachesClock) }

  /// Only publish crossings. The animated target can be far ahead of the actual window.
  private func observeClock(at value: CGFloat) {
    let reached: Bool
    if let plan {
      reached = value > ListFlightPose.handover && plan.folder.minY * (1 - value) <= clock
    } else {
      reached = value > 0.5
    }
    if reached != reachesClock { reachesClock = reached }
  }

  package var waitingForLink: Bool { shown == nil && tapped == nil }

  func tap(_ key: ListFolderKey) {
    tapped = (key, folders[key])
  }

  func hidesCover(_ id: String) -> Bool {
    plan?.covers.contains { textEquals($0.itemID, id) } == true
  }

  func settle(_ open: UserListPageState?) {
    spring = nil
    queued = nil
    tapped = nil
    focus = nil
    if shown !== open || open == nil {
      source = nil
      page = ListPagePlaces()
    }
    shown = open
    progress = open == nil ? 0 : 1
    clearMotion()
  }

  private func clearMotion() {
    measuring = false
    ready = false
    isFlying = false
    if reachesClock { reachesClock = false }
    plan = nil
    start = nil
    presentedProgress = nil
    dragStart = nil
    releaseSpeed = 0
  }

  func request(_ open: UserListPageState?, reduced: Bool = false) {
    queued = nil
    if reduced {
      let key = open == nil ? source : tapped?.0
      settle(open)
      source = open == nil ? nil : key
      focus = open == nil ? key.map(Focus.folder) : .name
      return
    }
    if let shown {
      if let open, textEquals(open.list.id, shown.list.id) {
        self.shown = open
        tapped = nil
        if isFlying && !measuring { spring = Spring(opening: true, speed: 0) }
        return
      }
      // A different list waits for this window to close. Never teleport a
      // partially opened window to a different folder.
      queued = open
      if measuring {
        finish(opening: false)
      } else if spring?.opening != false {
        takeOff()
        spring = Spring(opening: false, speed: releaseSpeed)
      }
    } else if let open {
      let origin = tapped.flatMap { $0.0.list == textKey(open.list.id) ? $0 : nil }
      tapped = nil
      source = origin?.0
      start = origin?.1
      page = ListPagePlaces()
      shown = open
      focus = nil
      isFlying = true
      measuring = true
    }
  }

  /// Triggered by the initial layout, after the name and sheet have reported.
  func measured() {
    guard measuring else { return }
    measuring = false
    ready = false
    plan = measure(start)
    spring = Spring(opening: true, speed: 0)
  }

  private func measure(_ place: ListFolderPlace?) -> ListFlightPlan? {
    guard let source, let place, let shown else { return nil }
    return page.plan(key: source, from: place, inside: bounds, items: shown.coverItems.map(\.id),
                     visible: { id in shown.shown.contains { textEquals($0.book.entry.itemId, id) } })
  }

  private func takeOff() {
    guard !isFlying else { return }
    focus = nil
    isFlying = true
    plan = measure(source.flatMap { folders[$0] })
    observeClock(at: progress)
  }

  func swipe(_ share: CGFloat, reduced: Bool) {
    guard !reduced, shown != nil, !measuring else { return }
    takeOff()
    spring = nil
    if dragStart == nil { dragStart = presentedProgress ?? progress }
    progress = max(0, (dragStart ?? 1) - ListFlightPose.swipeBackShare * share)
    observeClock(at: progress)
  }

  func release(commit: Bool, velocity: CGFloat, reduced: Bool, back: () -> Void) {
    dragStart = nil
    if !reduced, isFlying, !measuring {
      releaseSpeed = -velocity * ListFlightPose.swipeBackShare / max(1, bounds.width)
      if !commit { spring = Spring(opening: true, speed: releaseSpeed) }
    }
    if commit { back() }
  }

  // The moving parts have been mounted at the starting progress by now.
  // Interpolating springs compose with any unfinished spring on the same value.
  func animate(_ move: Spring) {
    guard spring == move else { return }
    if presentedProgress == nil { presentedProgress = progress }
    withAnimation(move.animation(from: progress), completionCriteria: .logicallyComplete) {
      target(move)
    } completion: { [weak self] in
      self?.land(move)
    }
  }

  func target(_ move: Spring) {
    guard move == spring else { return }
    progress = move.opening ? 1 : 0
  }

  /// Offscreen lazy cells can retain animations after the visible window has
  /// landed. Use the same threshold as Kotlin for the window itself.
  func presented(_ value: CGFloat, during move: Spring?) {
    guard isFlying, move == spring else { return }
    presentedProgress = value
    observeClock(at: value)
    guard let move, progress == (move.opening ? 1 : 0), abs(value - progress) <= 0.0005 else { return }
    land(move)
  }

  func land(_ move: Spring) {
    guard spring == move else { return }
    finish(opening: move.opening)
  }

  private func finish(opening: Bool) {
    spring = nil
    progress = opening ? 1 : 0
    clearMotion()
    if opening {
      focus = .name
    } else {
      shown = nil
      page = ListPagePlaces()
      focus = source.map(Focus.folder)
      source = nil
      if let queued { request(queued) }
    }
  }

  func standStill(at value: CGFloat) {
    spring = nil
    progress = value
    observeClock(at: value)
  }
}
