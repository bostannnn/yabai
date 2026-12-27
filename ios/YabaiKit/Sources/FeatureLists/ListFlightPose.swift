import CoreModel
import Foundation

struct ListFlightCover: Sendable, Equatable {
  let item: ReadableItem
  var itemID: String { item.id }
  let index: Int
  let from, to: CGRect
  var pileIndex: Int?
  var number: Int?
  var finished = false
  var shade: CGFloat = 0
}

enum ListFlightPose: Sendable {
  static let handover: CGFloat = 0.12
  static let swipeBackShare: CGFloat = 0.6
  static let aboveFolder: CGFloat = 60
  static let folderNameShare: CGFloat = 22 / 32

  static func ramp(_ progress: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
    let share = min(1, max(0, (progress - from) / (to - from)))
    return share * share * (3 - 2 * share)
  }

  static func between(_ from: CGRect, _ to: CGRect, _ share: CGFloat) -> CGRect {
    CGRect(x: from.minX + (to.minX - from.minX) * share, y: from.minY + (to.minY - from.minY) * share,
           width: from.width + (to.width - from.width) * share, height: from.height + (to.height - from.height) * share)
  }

  /// The colour fills the window it travels in. Beside the rail it ends under the clock, but only once the window is up there.
  static func field(from folder: CGRect?, to page: CGRect, clock: CGFloat, _ share: CGFloat) -> CGRect {
    let window = folder.map { between($0, page, share) } ?? page
    let top = max(window.minY, clock)
    return CGRect(x: window.minX, y: top, width: window.width, height: max(0, window.maxY - top))
  }

  static func corner(_ progress: CGFloat) -> CGFloat {
    26 + 20 * min(1, max(0, progress * 2))
  }

  private static func travel(_ index: Int, _ progress: CGFloat) -> CGFloat {
    let delay = CGFloat(index) * 0.05
    return ramp(progress, 0.02 + delay, 0.87 + delay)
  }

  static func cover(_ cover: ListFlightCover, _ progress: CGFloat, arc: CGFloat = 30) -> CGRect {
    let share = travel(cover.index, progress)
    let rise = sin(share * .pi) * arc * (1 - CGFloat(cover.index) * 0.2)
    return between(cover.from, cover.to, share).offsetBy(dx: 0, dy: -rise)
  }

  static func shade(_ index: Int, _ progress: CGFloat, _ shade: CGFloat, to end: CGFloat = 0) -> CGFloat {
    shade + (end - shade) * travel(index, progress)
  }

  static func name(_ progress: CGFloat) -> CGFloat { ramp(progress, 0, 0.85) }

  /// The name hurries ahead of the window. Coming from a low folder it would leave it over the upper edge and lie white
  /// on the drawer's words, so it stays just inside. The bend is soft and is gone at both ends.
  static func nameTop(_ wanted: CGFloat, windowTop: CGFloat, _ progress: CGFloat, inset: CGFloat = 10) -> CGFloat {
    let above = wanted - windowTop - inset
    let bend = 48 * progress * (1 - progress)
    return windowTop + inset + (above + sqrt(above * above + bend * bend)) / 2
  }

  static func nameTop(_ plan: ListFlightPlan, _ progress: CGFloat) -> CGFloat {
    guard let frames = plan.name else { return 0 }
    return nameTop(between(frames.from, frames.to, name(progress)).minY, windowTop: plan.folder.minY * (1 - progress), progress)
  }

  static func sheetBelow(_ progress: CGFloat) -> CGFloat { 1 - ramp(progress, 0.12, 1) }
  static func rest(_ progress: CGFloat) -> CGFloat { ramp(progress, 0.55, 0.95) }
}
