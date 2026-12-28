import SwiftUI
import YabaiUI

@MainActor @Observable public final class LibraryFoldState {
  // Holds commands only. While the list moves SwiftUI writes down which row is on top. Kept here, that row would be
  // read back as a command to scroll to it when the page updates in the middle of a drag.
  @ObservationIgnored private var position = ScrollPosition(idType: LibraryRowID.self)

  var scroll: ScrollPosition {
    get { position }
    set { withMutation(keyPath: \.scroll) { position = newValue } }
  }

  var scrollBinding: Binding<ScrollPosition> {
    access(keyPath: \.scroll)
    return Binding(get: { self.position }, set: { _ in })
  }

  @ObservationIgnored var y: CGFloat = 0
  /// SwiftUI goes back to the last command when the page's edges change, as under a keyboard. Without this that is the
  /// place the app chose last, mostly the top, and not where a finger left the list.
  func keepPlace() {
    guard position.y != y else { return }
    var place = ScrollPosition(idType: LibraryRowID.self)
    place.scrollTo(y: y)
    scroll = place
  }

  @ObservationIgnored var started = false
  @ObservationIgnored var cameUp = false
  @ObservationIgnored var phase = ScrollPhase.idle
  @ObservationIgnored var trip = 0
  @ObservationIgnored weak var mount: LibraryListMount?
  /// The books lie beside the list, and the list's own place says nothing about them. Set before a new layout, so that
  /// a last report of the old one can't close the header.
  @ObservationIgnored var apart = false

  public private(set) var offset: CGFloat = 0
  public private(set) var isUp: Bool
  private var travel: CGFloat
  private var pinned = false
  public var reduceMotion = false

  public init(range: CGFloat = 0) {
    travel = max(0, range)
    isUp = range <= 0
  }

  public var range: CGFloat {
    get { travel }
    set {
      let next = max(0, newValue)
      guard next != travel else { return }
      travel = next
      move(to: offset)
    }
  }

  public var held: Bool {
    get { pinned }
    set { if pinned != newValue { pinned = newValue } }
  }

  /// Only the moving layers should observe these values. The rest can observe isUp.
  public var scrolled: CGFloat { min(range, max(0, offset)) }
  public var pulled: CGFloat { max(0, -offset) }
  public var listTop: CGFloat { range - scrolled + pulled }
  public var progress: Float { range > 0 ? Float(scrolled / range) : 1 }
  public var pose: Float { reduceMotion ? (isUp ? 1 : 0) : progress }

  public func move(to value: CGFloat) {
    // Past the window, further scrolling must not wake the header.
    let next = min(range + 4, value)
    if next != offset { offset = next }
    let up = progress >= 0.5
    if up != isUp { isUp = up }
  }

  public func goal(velocity: CGFloat) -> CGFloat {
    LibraryFoldSnap(fold: self).goal(scrolled: scrolled, velocity: velocity)
  }
}

/// Capture only the two infrequently changing inputs. SwiftUI supplies the projected stop.
public struct LibraryFoldSnap: ScrollTargetBehavior {
  private let range: CGFloat
  private let held: Bool

  @MainActor public init(fold: LibraryFoldState) {
    self.init(range: fold.range, held: fold.held)
  }

  init(range: CGFloat, held: Bool) {
    self.range = range
    self.held = held
  }

  fileprivate func goal(scrolled: CGFloat, velocity: CGFloat) -> CGFloat {
    held ? range : libraryFoldGoal(scrolled: scrolled, range: range, velocity: velocity)
  }

  func destination(_ target: CGFloat, velocity: CGFloat) -> CGFloat {
    guard target < range, held || target > 0 else { return target }
    return goal(scrolled: target, velocity: velocity)
  }

  public func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
    target.rect.origin.y = destination(target.rect.minY, velocity: context.velocity.dy)
  }
}
