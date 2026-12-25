import CoreModel
import SwiftUI
import YabaiUI

private enum PlaceholderLayout {
  static let start: CGFloat = 0.15, end: CGFloat = 0.09, top: CGFloat = 0.08, bottom: CGFloat = 0.07
  static let compact: CGFloat = 110, badge: CGFloat = 32, minLabel: CGFloat = 9,
    minTitle: CGFloat = 11
  static let titleLines = 4, bylineLines = 4, steps = 6
  static let titleHeight: CGFloat = 1.15
}
struct PlaceholderTextBlock {
  var lines: [AppMeasuredTextLine]
  var style: AppTextStyle
  var fitted: Bool
  var height: CGFloat { CGFloat(lines.count) * style.lineHeight }
}
struct PlaceholderTextMeasure {
  let width: CGFloat
  func paragraph(
    _ text: String, style: AppTextStyle, size: CGFloat, maxLines: Int, lineHeight: CGFloat = 1.2
  ) -> PlaceholderTextBlock {
    let font = style.adjusted(size: size, lineHeight: size * lineHeight)
    let all = appMeasuredTextLines(text, style: font, width: width)
    var lines = Array(all.prefix(maxLines))
    let fitted = all.count <= maxLines && !all.dropLast().contains { splitsWordAt(text, $0.end) }
    if all.count > maxLines, !lines.isEmpty {
      let last = lines.removeLast()
      var shortened = last.text
      while !shortened.isEmpty
        && (appMeasuredTextLines(shortened + "…", style: font, width: width, wrap: false).first?
          .width ?? 0) > width
      { shortened.removeLast() }
      lines += appMeasuredTextLines(shortened + "…", style: font, width: width, wrap: false)
    }
    return .init(lines: lines, style: font, fitted: fitted)
  }
  func fit(
    _ text: String, style: AppTextStyle, from: CGFloat, to: CGFloat, maxLines: Int, height: CGFloat,
    lineHeight: CGFloat = 1.2
  ) -> PlaceholderTextBlock {
    for i in 0..<PlaceholderLayout.steps {
      let size = from + (to - from) * CGFloat(i) / CGFloat(PlaceholderLayout.steps - 1)
      let block = paragraph(
        text, style: style, size: size, maxLines: maxLines, lineHeight: lineHeight)
      if block.fitted && block.height <= height { return block }
    }
    let count = min(maxLines, max(1, Int(max(0, height) / max(1, to * lineHeight))))
    var block = paragraph(text, style: style, size: to, maxLines: count, lineHeight: lineHeight)
    block.fitted = false
    return block
  }
  func within(_ text: String?, style: AppTextStyle, size: CGFloat, height: CGFloat)
    -> PlaceholderTextBlock?
  {
    guard let text else { return nil }
    for count in stride(from: PlaceholderLayout.bylineLines, through: 1, by: -1) {
      let result = paragraph(text, style: style, size: size, maxLines: count)
      if result.height <= height { return result }
    }
    return nil
  }
}
public struct LibraryCoverPlaceholder: View {
  let item: ReadableItem
  let reserveTopBadge: Bool
  let reserveBottomBadge: Bool
  public init(item: ReadableItem, reserveTopBadge: Bool = false, reserveBottomBadge: Bool = false) {
    self.item = item
    self.reserveTopBadge = reserveTopBadge
    self.reserveBottomBadge = reserveBottomBadge
  }
  public var body: some View {
    let spec = libraryCoverPlaceholderSpec(item)
    Canvas { context, size in
      context.fill(
        Path(CGRect(origin: .zero, size: size)), with: .color(spec.palette.container.color))
      let compact = size.width < PlaceholderLayout.compact
      let left = size.width * PlaceholderLayout.start
      let width = size.width * (1 - PlaceholderLayout.start - PlaceholderLayout.end)
      let top = max(
        size.height * PlaceholderLayout.top,
        !compact && reserveTopBadge ? PlaceholderLayout.badge : 0)
      let bottom = min(
        size.height * (1 - PlaceholderLayout.bottom),
        size.height - (!compact && reserveBottomBadge ? PlaceholderLayout.badge : 0))
      let height = bottom - top
      guard width >= 1, height >= 1 else { return }
      let measure = PlaceholderTextMeasure(width: width)
      let label = DesignTokens.Typography.labelMedium
      func draw(_ block: PlaceholderTextBlock, x: CGFloat = 0, y: CGFloat, muted: Bool = false) {
        for (index, line) in block.lines.enumerated() {
          context.draw(
            Text(line.text).font(block.style.font).foregroundColor(
              spec.palette.content.color.opacity(muted ? 0.85 : 1)),
            at: CGPoint(x: left + x, y: y + CGFloat(index) * block.style.lineHeight),
            anchor: .topLeading)
        }
      }
      if compact {
        let glyph =
          spec.number ?? spec.heading.unicodeScalars.first(where: {
            CharacterSet.alphanumerics.contains($0)
          }).map { rootUpper(String($0)) } ?? "?"
        let block = measure.fit(
          glyph, style: label, from: min(width, height) * 0.7, to: min(width, height) * 0.3,
          maxLines: 1, height: height)
        draw(
          block, x: (width - (block.lines.first?.width ?? 0)) / 2,
          y: top + (height - block.height) / 2)
        return
      }
      let gap = width * 0.05
      let bylineSize = max(width * 0.10, PlaceholderLayout.minLabel)
      let tag = measure.paragraph(
        spec.formatLabel, style: label, size: max(width * 0.095, PlaceholderLayout.minLabel),
        maxLines: 1)
      draw(tag, y: bottom - tag.height)
      switch spec.style {
      case .TitleCover:
        let minimum = max(width * 0.10, PlaceholderLayout.minTitle)
        func title(_ reserved: Int) -> PlaceholderTextBlock {
          let byline = spec.byline.map {
            measure.paragraph($0, style: label, size: bylineSize, maxLines: reserved)
          }
          return measure.fit(
            spec.heading, style: AppBookType.title(spec.heading, style: LoopType.title), from: max(width * 0.15, minimum),
            to: minimum,
            maxLines: PlaceholderLayout.titleLines,
            height: height - tag.height - gap - (byline.map { $0.height + gap } ?? 0),
            lineHeight: PlaceholderLayout.titleHeight)
        }
        var block = title(2)
        if !block.fitted { block = title(1) }
        draw(block, y: top)
        let y = top + block.height + gap
        if let byline = measure.within(
          spec.byline, style: label, size: bylineSize, height: bottom - tag.height - gap - y)
        {
          draw(byline, y: y, muted: true)
        }
      case .SeriesNumber:
        var series = measure.paragraph(
          rootUpper(spec.heading), style: AppBookType.title(spec.heading, style: label),
          size: max(width * 0.095, PlaceholderLayout.minLabel), maxLines: 2)
        let prefix = spec.numberPrefix.map {
          measure.paragraph($0, style: label, size: bylineSize, maxLines: 1)
        }
        let number = measure.fit(
          spec.number ?? "", style: label, from: width * 0.42, to: width * 0.19, maxLines: 1,
          height: height)
        let stack = tag.height + gap + number.height + (prefix?.height ?? 0)
        func bylineRoom() -> CGFloat { height - series.height - gap - stack - gap * 0.5 }
        var byline = measure.within(
          spec.byline, style: label, size: bylineSize, height: bylineRoom())
        if spec.byline != nil && byline == nil && series.lines.count > 1 {
          series = measure.paragraph(
            rootUpper(spec.heading), style: AppBookType.title(spec.heading, style: label),
            size: max(width * 0.095, PlaceholderLayout.minLabel), maxLines: 1)
          byline = measure.within(spec.byline, style: label, size: bylineSize, height: bylineRoom())
        }
        draw(series, y: top, muted: true)
        var y = bottom - tag.height - gap
        if let byline {
          y -= byline.height
          draw(byline, y: y, muted: true)
          y -= gap * 0.5
        }
        y -= number.height
        draw(number, y: y)
        if let prefix { draw(prefix, y: y - prefix.height, muted: true) }
      }
    }.accessibilityHidden(true)
  }
}
