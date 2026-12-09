import SwiftUI
import YabaiUI

extension ReaderColor {
  public init(_ color: AppRGBA) {
    self.init(
      red: Float(color.red), green: Float(color.green), blue: Float(color.blue),
      alpha: Float(color.alpha))
  }
  public var pageColor: AppRGBA {
    .init(red: Double(red), green: Double(green), blue: Double(blue), alpha: Double(alpha))
  }
  public var color: Color { pageColor.color }
}
public enum ReaderPageNumberDefaults {
  public static let horizontalInset = AppLayout.actionGap
  public static let verticalInset: CGFloat = 3
  public static let bottomInset = AppLayout.controlInset
  public static let pillContainer = ReaderColor(red: 0, green: 0, blue: 0, alpha: 0.6)
  public static let pillText = ReaderColor(red: 1, green: 1, blue: 1, alpha: 0.92)
}
public struct ReaderPageNumbers: View {
  let numbers: [ReaderPageNumber]
  let style: ReaderPageNumberStyle
  public init(numbers: [ReaderPageNumber], style: ReaderPageNumberStyle) {
    self.numbers = numbers
    self.style = style
  }
  public var body: some View {
    PageNumberLayout(numbers: numbers) {
      ForEach(Array(numbers.enumerated()), id: \.offset) { _, number in
        ReaderPageNumberLabel(label: number.label, style: style)
      }
    }.allowsHitTesting(false)
  }
}
private struct PageNumberLayout: Layout {
  let numbers: [ReaderPageNumber]
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let sizes = subviews.map { $0.sizeThatFits(.init(width: proposal.width, height: nil)) }
    return .init(
      width: proposal.width ?? sizes.reduce(0) { $0 + $1.width },
      height: proposal.height ?? sizes.map(\.height).max() ?? 0)
  }
  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    for (number, view) in zip(numbers, subviews) {
      let size = view.sizeThatFits(.init(width: bounds.width, height: nil))
      let x =
        (try? readerPageNumberLeft(
          centerFraction: number.centerFraction, containerWidth: Int(bounds.width),
          labelWidth: Int(size.width))) ?? 0
      view.place(
        at: .init(x: bounds.minX + CGFloat(x), y: bounds.midY - size.height / 2),
        proposal: .init(size))
    }
  }
}
public struct ReaderPageNumberLabel: View {
  let label: String
  let style: ReaderPageNumberStyle
  public init(label: String, style: ReaderPageNumberStyle) {
    self.label = label
    self.style = style
  }
  public var body: some View {
    Group {
      switch style {
      case .OnPaper(let color): Text(label).foregroundStyle(color.color)
      case .OnImage:
        Text(label).foregroundStyle(ReaderPageNumberDefaults.pillText.color)
          .padding(.horizontal, ReaderPageNumberDefaults.horizontalInset).padding(
            .vertical, ReaderPageNumberDefaults.verticalInset
          )
          .background(
            ReaderPageNumberDefaults.pillContainer.color,
            in: RoundedRectangle(cornerRadius: DesignTokens.Radius.radiusControl))
      }
    }.appTextStyle(DesignTokens.Typography.labelMedium).monospacedDigit().lineLimit(1)
      .allowsHitTesting(false)
  }
}
public struct ReaderPageNumberPills: View {
  let numbers: [ReaderPageNumber]
  public init(numbers: [ReaderPageNumber]) { self.numbers = numbers }
  public var body: some View {
    VStack(spacing: ReaderChromeDefaults.noGap) {
      Spacer()
      ReaderPageNumbers(numbers: numbers, style: .OnImage).fixedSize(
        horizontal: false, vertical: true)
    }.padding(.bottom, ReaderPageNumberDefaults.bottomInset).allowsHitTesting(false)
  }
}
public let ReaderPageNumberChoices = [true, false]
public struct ReaderPageNumberChoiceRow: View {
  let visible: Bool
  let onVisibleChanged: (Bool) -> Void
  let label: String
  public init(
    visible: Bool, onVisibleChanged: @escaping (Bool) -> Void, label: String = "Page number"
  ) {
    self.visible = visible
    self.onVisibleChanged = onVisibleChanged
    self.label = label
  }
  public var body: some View {
    AppChoiceRow(
      label, options: ReaderPageNumberChoices, selected: visible, onSelected: onVisibleChanged,
      optionLabel: { $0 ? "Show" : "Hide" })
  }
}
