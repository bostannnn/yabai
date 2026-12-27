import SwiftUI
import YabaiUI

private struct HeadingMiddle: PreferenceKey {
  static let defaultValue = DesignTokens.Radius.radiusSheet
  static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}

/// The stack is full width. Only the controls are inset.
package struct LibraryFoldHeading<Content: View>: View {
  @Environment(\.loopColors) private var colors
  let start: CGFloat
  let end: CGFloat
  let content: Content

  package init(start: CGFloat = AppLayout.gutter, end: CGFloat = AppLayout.gutter,
               @ViewBuilder content: () -> Content) {
    self.start = start
    self.end = end
    self.content = content()
  }

  package var body: some View {
    let radius = DesignTokens.Radius.radiusSheet
    let shape = UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius)
    content
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.leading, start).padding(.trailing, end)
      .padding(.top, AppLayout.gridGap)
      .padding(.bottom, -AppLayout.actionGap)
      .background {
        GeometryReader { proxy in
          shape.fill(colors.background)
            .overlay {
              shape.strokeBorder(colors.hair, lineWidth: AppLayout.hairline)
                .padding([.horizontal, .bottom], -AppLayout.hairline)
                .clipped()
            }
            .preference(key: HeadingMiddle.self, value: proxy.size.height / 2)
        }
      }
      .overlay(alignment: .top) {
        Capsule().fill(colors.onBackground.opacity(0.2))
          .frame(width: AppLayout.chipHeight, height: AppLayout.smallGap)
          .padding(.top, LoopPileType.gap).allowsHitTesting(false)
      }
      .overlay(alignment: .bottom) {
        LinearGradient(colors: [colors.background, colors.background.opacity(0)],
                       startPoint: .top, endPoint: .bottom)
          .frame(height: AppLayout.actionGap).offset(y: AppLayout.actionGap)
          .allowsHitTesting(false)
      }
      .accessibilityElement(children: .contain)
      .accessibilityIdentifier("library-list-top")
  }
}

package extension View {
  func libraryFoldGround(range: CGFloat) -> some View {
    modifier(FoldGround(range: range))
  }
}

private struct FoldGround: ViewModifier {
  @Environment(\.loopColors) private var colors
  let range: CGFloat

  func body(content: Content) -> some View {
    content.backgroundPreferenceValue(HeadingMiddle.self) { middle in
      GeometryReader { proxy in
        let start = range + middle
        let remaining = max(0, proxy.size.height - start)
        Rectangle().fill(colors.background)
          .containerRelativeFrame(.vertical) { height, _ in remaining + height }
          .offset(y: start).allowsHitTesting(false)
      }
    }
  }
}
