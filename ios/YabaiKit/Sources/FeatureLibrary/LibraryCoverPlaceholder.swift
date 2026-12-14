import CoreModel
import Foundation
import YabaiUI

internal enum LibraryCoverPlaceholderStyle: Hashable, Sendable { case TitleCover, SeriesNumber }
internal struct LibraryCoverPlaceholderPalette: Hashable, Sendable {
  let container: AppRGBA
  let content: AppRGBA
}
internal struct LibraryCoverPlaceholderSpec: Hashable, Sendable {
  let style: LibraryCoverPlaceholderStyle
  let heading: String
  let byline: String?
  let number: String?
  let numberPrefix: String?
  let formatLabel: String
  let palette: LibraryCoverPlaceholderPalette
}
internal func libraryCoverPlaceholderSpec(_ item: ReadableItem) -> LibraryCoverPlaceholderSpec {
  let format = item.format.rawValue
  let comic = item.comicMetadata
  let series = comic?.series.flatMap(coverDisplayText)
  let issue = comic?.issueNumber.flatMap { raw -> String? in
    let value = trimmed(raw)
    let without = literalPrefix(value, "#") ? String(value.dropFirst()) : value
    return nonblank(trimmed(without)).map { "#\($0)" }
  }
  let volume = comic?.volume.flatMap {
    nonblank(
      trimmed(
        libraryRegexReplace(trimmed($0), #"^(?i:vol(ume)?\.?|v)[ \t\n\x0B\f\r]*(?=[0-9])"#, "")))
  }
  if item.format.isComicReaderFormat(), let series, issue != nil || volume != nil {
    let byline = comic?.issueTitle.flatMap(coverDisplayText).flatMap {
      caseInsensitiveCompare($0, series) == 0 ? nil : $0
    }
    return LibraryCoverPlaceholderSpec(
      style: .SeriesNumber, heading: series, byline: byline, number: issue ?? volume,
      numberPrefix: issue == nil ? "Vol." : nil, formatLabel: format,
      palette: placeholderPalette(series))
  }
  let title = coverDisplayText(item.title) ?? format
  return LibraryCoverPlaceholderSpec(
    style: .TitleCover, heading: title,
    byline: (item.bookMetadata?.primaryAuthor() ?? comic?.writers.first).flatMap(coverDisplayText),
    number: nil, numberPrefix: nil, formatLabel: format, palette: placeholderPalette(title))
}
private func coverDisplayText(_ value: String) -> String? {
  nonblank(
    trimmed(
      libraryRegexReplace(
        value.replacingOccurrences(of: "_", with: " ", options: .literal), #"[ \t\n\x0B\f\r]+"#, " "
      )))
}
internal func splitsWordAt(_ text: String, _ index: Int) -> Bool {
  let units = Array(text.utf16)
  guard index > 0 && index < units.count else { return false }
  func word(_ unit: UInt16) -> Bool {
    guard let scalar = UnicodeScalar(unit) else { return false }
    let category = scalar.properties.generalCategory
    let letterOrDigit = [
      .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
      .decimalNumber,
    ].contains(category)
    return letterOrDigit && !scalar.properties.isIdeographic && !(0x3040...0x309F).contains(unit)
      && !(0x30A0...0x30FF).contains(unit) && !(0x31F0...0x31FF).contains(unit)
  }
  return word(units[index - 1]) && word(units[index])
}
private func placeholderPalette(_ key: String) -> LibraryCoverPlaceholderPalette {
  let hash = Int(kotlinStringHashCode(rootLower(trimmed(key))))
  let index =
    (hash % PlaceholderPalettes.count + PlaceholderPalettes.count) % PlaceholderPalettes.count
  return PlaceholderPalettes[index]
}
private let PlaceholderPalettes: [LibraryCoverPlaceholderPalette] = [
  (0xFF0F_6E56, 0xFFE1_F5EE), (0xFF99_3C1D, 0xFFFA_ECE7), (0xFF53_4AB7, 0xFFEE_EDFE),
  (0xFF18_5FA5, 0xFFE6_F1FB), (0xFF99_3556, 0xFFFB_EAF0), (0xFF85_4F0B, 0xFFFA_EEDA),
  (0xFF3B_6D11, 0xFFEA_F3DE), (0xFF5F_5E5A, 0xFFF1_EFE8), (0xFF0C_447C, 0xFFE6_F1FB),
  (0xFF3C_3489, 0xFFEE_EDFE), (0xFF72_243E, 0xFFFB_EAF0), (0xFF08_5041, 0xFFE1_F5EE),
].map { (a: UInt32, b: UInt32) in
  LibraryCoverPlaceholderPalette(
    container: AppRGBA(argb: Int32(bitPattern: a)), content: AppRGBA(argb: Int32(bitPattern: b)))
}

extension LibraryCoverPlaceholderSpec {
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.style == rhs.style
      && textKey(lhs.heading) == textKey(rhs.heading)
      && lhs.byline.map(textKey) == rhs.byline.map(textKey)
      && lhs.number.map(textKey) == rhs.number.map(textKey)
      && lhs.numberPrefix.map(textKey) == rhs.numberPrefix.map(textKey)
      && textKey(lhs.formatLabel) == textKey(rhs.formatLabel)
      && lhs.palette == rhs.palette
  }
  func hash(into hasher: inout Hasher) {
    hasher.combine(self.style)
    hasher.combine(textKey(self.heading))
    hasher.combine(self.byline.map(textKey))
    hasher.combine(self.number.map(textKey))
    hasher.combine(self.numberPrefix.map(textKey))
    hasher.combine(textKey(self.formatLabel))
    hasher.combine(self.palette)
  }
}
