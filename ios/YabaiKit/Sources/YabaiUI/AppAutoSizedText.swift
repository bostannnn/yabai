import SwiftUI

/// Measures complete native text at each style, largest first. Only the fallback may ellipsize.
public struct AppAutoSizedText: View {
  let text: String
  let styles: [AppTextStyle]
  let maxLines: Int
  let centered: Bool
  public init(_ text: String, styles: [AppTextStyle], maxLines: Int, centered: Bool = false) {
    self.text = text
    self.styles = styles
    self.maxLines = max(1, maxLines)
    self.centered = centered
  }
  public var body: some View {
    AppTextFitLayout(lineHeights: styles.map(\.lineHeight), maxLines: maxLines, centered: centered) {
      ForEach(styles.indices, id: \.self) { index in
        Text(text).appTextStyle(styles[index])
          .fixedSize(horizontal: false, vertical: true)
      }
      if let smallest = styles.last {
        Text(text).appTextStyle(smallest).lineLimit(maxLines).truncationMode(.tail)
          .fixedSize(horizontal: false, vertical: true)
      }
    }.clipped().accessibilityElement(children: .ignore).accessibilityLabel(text)
  }
}

private struct AppTextFitLayout: Layout {
  let lineHeights: [CGFloat]
  let maxLines: Int
  let centered: Bool
  private func fittingIndex(width: CGFloat?, subviews: Subviews) -> Int? {
    for (index, lineHeight) in lineHeights.enumerated() where subviews.indices.contains(index) {
      let size = subviews[index].sizeThatFits(.init(width: width, height: nil))
      if size.height <= (lineHeight * CGFloat(maxLines)).rounded(.up),
        width.map({ size.width <= $0 + 0.5 }) ?? true
      { return index }
    }
    return subviews.indices.last
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let index = fittingIndex(width: proposal.width, subviews: subviews) else { return .zero }
    let size = subviews[index].sizeThatFits(.init(width: proposal.width, height: nil))
    return CGSize(width: proposal.width ?? size.width, height: size.height)
  }
  func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    guard let index = fittingIndex(width: bounds.width, subviews: subviews) else { return }
    // SwiftUI still draws an unplaced subview at the origin. Put measuring candidates beyond
    // the clipped bounds, leaving exactly one rendered and accessible text value.
    for other in subviews.indices where other != index {
      subviews[other].place(at: CGPoint(x: bounds.maxX + bounds.width, y: bounds.minY),
                            anchor: .topLeading, proposal: .init(width: bounds.width, height: nil))
    }
    let origin = centered ? CGPoint(x: bounds.midX, y: bounds.minY) : bounds.origin
    subviews[index].place(at: origin, anchor: centered ? .top : .topLeading,
                          proposal: .init(width: bounds.width, height: nil))
  }
}
