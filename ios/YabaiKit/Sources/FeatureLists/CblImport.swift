import CoreModel
import FeatureLibrary
import Foundation

public struct CblReadingList: Hashable, Sendable, ModelCopying {
  public var name: String?
  public var books: [CblBook]
  public init(name: String?, books: [CblBook]) {
    self.name = name
    self.books = books
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.name.map(textKey) == rhs.name.map(textKey) && lhs.books == rhs.books
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.name.map(textKey))
    hasher.combine(self.books)
  }
}

public struct CblBook: Hashable, Sendable, ModelCopying {
  public var series: String
  public var number: String
  public var volume: String?
  public var year: String?
  public init(series: String, number: String, volume: String? = nil, year: String? = nil) {
    self.series = series
    self.number = number
    self.volume = volume
    self.year = year
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.series) == textKey(rhs.series) && textKey(lhs.number) == textKey(rhs.number)
      && lhs.volume.map(textKey) == rhs.volume.map(textKey)
      && lhs.year.map(textKey) == rhs.year.map(textKey)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.series))
    hasher.combine(textKey(self.number))
    hasher.combine(self.volume.map(textKey))
    hasher.combine(self.year.map(textKey))
  }
}

public struct CblImport: Hashable, Sendable, ModelCopying {
  public var name: String
  public var items: [ReadableItem]
  public var found: Int
  public init(name: String, items: [ReadableItem], found: Int) {
    self.name = name
    self.items = items
    self.found = found
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.name) == textKey(rhs.name) && lhs.items == rhs.items && lhs.found == rhs.found
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.name))
    hasher.combine(self.items)
    hasher.combine(self.found)
  }
}

extension CblImport {
  public var total: Int { items.count }
  public var summary: String {
    let missing = total - found
    if missing == 0 { return total == 1 ? "Imported 1 issue" : "Imported all \(total) issues" }
    return
      "Imported \(found) of \(total) issues; \(missing) \(missing == 1 ? "isn't" : "aren't") in your library"
  }
}
/// XMLParser decodes the XML text; token extraction preserves Kotlin's tolerance of fragments and missing fields.
public func parseCbl(_ text: String) -> CblReadingList? {
  guard let tags = try? NSRegularExpression(pattern: "<Book\\b([^>]*)>", options: .caseInsensitive),
    let attrs = try? NSRegularExpression(pattern: "(\\w+)\\s*=\\s*\"([^\"]*)\"")
  else { return nil }
  let ns = text as NSString
  let books = tags.matches(in: text, range: NSRange(location: 0, length: ns.length)).compactMap {
    match -> CblBook? in
    let inner = ns.substring(with: match.range(at: 1))
    let ins = ns.substring(with: match.range(at: 1)) as NSString
    let fields = ModelStringMap(
      attrs.matches(in: inner, range: NSRange(location: 0, length: ins.length)).map {
        (
          rootLower(ins.substring(with: $0.range(at: 1))),
          xmlText(ins.substring(with: $0.range(at: 2)))
        )
      })
    guard let series = fields["series"].map(trimmed), !series.isEmpty,
      let number = fields["number"].map(trimmed), !number.isEmpty
    else { return nil }
    return CblBook(
      series: series, number: number, volume: fields["volume"].map(trimmed),
      year: fields["year"].map(trimmed))
  }
  guard !books.isEmpty else { return nil }
  let before =
    text.range(of: "<Books", options: .literal).map { String(text[..<$0.lowerBound]) } ?? text
  let pattern = try? NSRegularExpression(
    pattern: "<Name>(.*?)</Name>", options: [.caseInsensitive, .dotMatchesLineSeparators])
  let name = pattern?.firstMatch(
    in: before, range: NSRange(location: 0, length: before.utf16.count)
  ).map { trimmed(xmlText((before as NSString).substring(with: $0.range(at: 1)))) }
  return CblReadingList(name: name.flatMap { $0.isEmpty ? nil : $0 }, books: books)
}
private final class CblTextParser: NSObject, XMLParserDelegate {
  var text = ""
  func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }
}
private func xmlText(_ value: String) -> String {
  // Kotlin decodes exactly these five entities, once. Protect other entities and raw markup.
  let escaped = value.replacingOccurrences(of: "&", with: "&amp;", options: .literal)
    .replacingOccurrences(of: "<", with: "&lt;", options: .literal).replacingOccurrences(
      of: ">", with: "&gt;", options: .literal)
  var prepared = escaped.replacingOccurrences(of: "\r", with: "&#13;", options: .literal)
  for entity in ["lt", "gt", "quot", "apos", "amp"] {
    prepared = prepared.replacingOccurrences(
      of: "&amp;\(entity);", with: "&\(entity);", options: .literal)
  }
  let delegate = CblTextParser()
  let parser = XMLParser(data: Data(("<text>" + prepared + "</text>").utf8))
  parser.shouldResolveExternalEntities = false
  parser.delegate = delegate
  return parser.parse() ? delegate.text : value
}
public func matchCbl(_ cbl: CblReadingList, _ library: [ReadableItem], fallbackName: String)
  -> CblImport
{
  var comics = ModelOrderedMap<ListsPair<[UInt16], [UInt16]>, [ReadableItem]>()
  for item in library where item.comicMetadata?.issueNumber != nil && !item.isSeriesContainer() {
    let key = ListsPair(
      textKey(seriesKey(item.comicMetadata?.series ?? item.title)),
      textKey(numberKey(item.comicMetadata?.issueNumber ?? "")))
    comics[key, default: []].append(item)
  }
  var found = 0
  let items = cbl.books.map { book -> ReadableItem in
    let candidates =
      comics[ListsPair(textKey(seriesKey(book.series)), textKey(numberKey(book.number)))] ?? []
    var best: ReadableItem?
    var score = Int.min
    for item in candidates {
      let s = agreement(book, item)
      if s > score {
        best = item
        score = s
      }
    }
    if let best {
      found += 1
      return best
    }
    return ReadableItem(
      id: "cbl:\(seriesKey(book.series))#\(numberKey(book.number))", sourceType: .LOCAL,
      libraryId: "", title: "\(book.series) #\(book.number)", format: .CBZ, kind: .COMIC,
      comicMetadata: ComicMetadata(
        series: book.series, volume: book.volume, issueNumber: book.number))
  }
  return CblImport(name: cbl.name ?? fallbackName, items: items, found: found)
}
private func agreement(_ book: CblBook, _ item: ReadableItem) -> Int {
  var score = 0
  if let year = book.year, let y = item.publishedYear, textEquals(String(y), year) { score += 2 }
  if let volume = book.volume, let itemVolume = item.comicMetadata?.volume,
    volume.isEmpty || itemVolume.range(of: volume, options: .literal) != nil
  {
    score += 1
  }
  return score
}
func seriesKey(_ series: String) -> String {
  var value = rootLower(series).replacingOccurrences(
    of: "\\([0-9]{4}\\)", with: "", options: .regularExpression)
  if literalPrefix(value, "the ") { value = String(value.dropFirst(4)) }
  return String(
    decoding: value.utf16.filter { unit in
      guard let scalar = UnicodeScalar(unit) else { return false }
      switch scalar.properties.generalCategory {
      case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
        .decimalNumber:
        return true
      default: return false
      }
    }, as: UTF16.self)
}
func numberKey(_ number: String) -> String {
  let units = Array(rootLower(trimmed(number)).utf16)
  let dot = units.firstIndex(of: 46) ?? units.count
  let whole = Array(units.prefix(dot))
  let stripped = whole.drop { $0 == 48 }
  let key =
    stripped.isEmpty ? (whole.isEmpty ? "" : "0") : String(decoding: stripped, as: UTF16.self)
  let fraction = dot < units.count ? Array(units.dropFirst(dot + 1)) : []
  let fractionKey = String(
    decoding: fraction.reversed().drop { $0 == 48 }.reversed(), as: UTF16.self)
  return fractionKey.isEmpty ? key : key + "." + fractionKey
}
