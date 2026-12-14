import CoreText
import Foundation

#if os(iOS)
  import UIKit
#else
  import AppKit
#endif

/// Text fitting for generated jackets. Indices stay in UTF-16, as Compose's TextLayoutResult.
public struct AppMeasuredTextLine: Sendable {
  public let text: String
  public let end: Int
  public let width: CGFloat
}
public func appMeasuredTextLines(
  _ text: String, style: AppTextStyle, width: CGFloat, wrap: Bool = true
) -> [AppMeasuredTextLine] {
  guard width > 0, !text.isEmpty else { return [] }
  let font: CTFont
  if let face = style.loopBookFace {
    font = face
  } else if style.family != .book, let face = AppFonts.face(size: style.size, weight: style.weight) {
    font = face
  } else {
    #if os(iOS)
      let weight: UIFont.Weight =
        style.weight >= 700
        ? .bold
        : style.weight >= 600
          ? .semibold : style.weight >= 500 ? .medium : style.weight <= 300 ? .light : .regular
      let system = UIFont.systemFont(ofSize: style.size, weight: weight)
      let descriptor =
        style.family == .book
        ? system.fontDescriptor.withDesign(.serif) ?? system.fontDescriptor : system.fontDescriptor
      let native = UIFont(descriptor: descriptor, size: style.size)
    #else
      let weight: NSFont.Weight =
        style.weight >= 700
        ? .bold
        : style.weight >= 600
          ? .semibold : style.weight >= 500 ? .medium : style.weight <= 300 ? .light : .regular
      let system = NSFont.systemFont(ofSize: style.size, weight: weight)
      let descriptor =
        style.family == .book
        ? system.fontDescriptor.withDesign(.serif) ?? system.fontDescriptor : system.fontDescriptor
      let native = NSFont(descriptor: descriptor, size: style.size) ?? system
    #endif
    font = CTFontCreateWithName(native.fontName as CFString, style.size, nil)
  }
  let string = NSAttributedString(
    string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
  let typesetter = CTTypesetterCreateWithAttributedString(string)
  var offset = 0
  var result: [AppMeasuredTextLine] = []
  while offset < string.length {
    let count =
      wrap ? max(1, CTTypesetterSuggestLineBreak(typesetter, offset, Double(width))) : string.length
    let line = CTTypesetterCreateLine(typesetter, CFRange(location: offset, length: count))
    let substring = (text as NSString).substring(with: NSRange(location: offset, length: count))
    offset += count
    result.append(
      .init(
        text: substring, end: offset,
        width: CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))))
    if !wrap { break }
  }
  return result
}
