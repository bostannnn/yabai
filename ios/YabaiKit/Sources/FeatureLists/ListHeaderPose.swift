import Foundation

struct ListHeaderPose: Equatable, Sendable {
  let remaining: CGFloat
  let translation: CGFloat
  let alpha: CGFloat
}

/// Scroll a tall header until its last button fits, then hold it under the rising sheet.
func listHeaderPose(height: CGFloat, room: CGFloat, scroll: CGFloat) -> ListHeaderPose {
  let travel = max(1, min(height, room))
  let left = max(0, height - scroll)
  let held = max(0, travel - left)
  return ListHeaderPose(remaining: left, translation: held, alpha: max(0, 1 - held / (travel * 0.6)))
}
