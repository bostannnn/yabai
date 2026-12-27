import SwiftUI

package enum LoopListPageStyle {
  package static let barHeight: CGFloat = 52
  package static let nameInset = AppLayout.gutter + AppLayout.smallGap
  package static let name = LoopControlType.style(32, 800, -1.6).adjusted(lineHeight: 32 * 1.12)
  package static let wideName = LoopControlType.style(26, 800, -1.3).adjusted(lineHeight: 30)
  package static let caption = LoopControlType.style(15, 650, 0).adjusted(lineHeight: 15 * 1.3)
  package static let fact = LoopControlType.style(13.5, 620, -0.1)
  package static let count = fact.adjusted(weight: 800)
  package static let resumeAction = LoopControlType.style(12, 650, 0)
  package static let resumeTitle = LoopControlType.style(16, 760, -0.5)
  package static let resumeRadius: CGFloat = 18
  package static let resumeGap: CGFloat = 18
  package static let coverWidth: CGFloat = 36
  package static let coverRadius: CGFloat = 3
}

/// Keep the number within the jacket's 32-point clearance, including its inset.
/// The full number is also part of the book's spoken value.
package struct LoopListBadgeSize: ViewModifier {
  @Environment(\.appTypeScale) private var scale
  package init() {}
  package func body(content: Content) -> some View {
    content.environment(\.appTypeScale, min(scale, 1.2))
  }
}
