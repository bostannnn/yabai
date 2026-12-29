// Port of LibrarySearchMatches.kt. Keep behavior aligned with Android.
import Foundation

public enum LibrarySearchMatchSource: String, CaseIterable, Sendable, Hashable {
  case DESCRIPTION, TAG, GENRE
  public var label: String {
    switch self {
    case .DESCRIPTION: "In the description"
    case .TAG: "Tag"
    case .GENRE: "Genre"
    }
  }
}

public struct LibrarySearchSnippet: Hashable, Sendable, ModelCopying {
  public var text: String
  public var matches: [Range<Int>]
  public var source: LibrarySearchMatchSource

  public init(
    text: String,
    matches: [Range<Int>],
    source: LibrarySearchMatchSource
  ) {
    self.text = text
    self.matches = matches
    self.source = source
  }
}

public struct LibrarySearchTagSuggestion: Hashable, Sendable, ModelCopying {
  public var chip: LibraryBrowseChip
  public var count: Int

  public init(
    chip: LibraryBrowseChip,
    count: Int
  ) {
    self.chip = chip
    self.count = count
  }
}

public enum LibrarySearchError: Error { case negativeLimit }

/// Lowercase without accents, the way search reads; every UTF-16 unit keeps its place.
private func searchKey(_ text: String) -> String {
  if text.utf8.allSatisfy({ $0 < 128 }) { return text.lowercased() }
  return String(decoding: text.utf16.map { unit in
    Int(unit) < searchKeyTable.count ? searchKeyTable[Int(unit)] : searchKeyUnit(unit)
  }, as: UTF16.self)
}
/// Latin, Greek and Cyrillic, worked out once: descriptions are long and are read again for every letter typed.
private let searchKeyTable: [UInt16] = (0..<0x530).map(searchKeyUnit)
private func searchKeyUnit(_ unit: UInt16) -> UInt16 {
  // Half of a pair, as in an emoji.
  guard let scalar = Unicode.Scalar(unit) else { return unit }
  let lower = scalar.properties.lowercaseMapping
  for value in [searchFold(lower), lower] where value.utf16.count == 1 { return value.utf16.first ?? unit }
  return unit
}
private func searchMatchTokens(_ query: String) -> [String] {
  words(searchKey(query)).map(trimmed).filter { !$0.isEmpty }
}
private func holdsAll(_ value: String, _ tokens: [String]) -> Bool {
  tokens.allSatisfy { literalContains(searchKey(value), $0) }
}
public func librarySearchSnippet(_ item: ReadableItem, _ query: String) -> LibrarySearchSnippet? {
  let tokens = searchMatchTokens(query)
  if tokens.isEmpty { return nil }
  let f = item.facetMetadata()
  let named =
    [item.title, item.libraryPrimaryText(), item.librarySecondaryText()].compactMap { $0 }
    + f.authors + f.writers + f.series
  if named.contains(where: { holdsAll($0, tokens) }) { return nil }
  for (values, source) in [(f.tags, LibrarySearchMatchSource.TAG), (f.genres, .GENRE)] {
    if let value = values.first(where: { holdsAll($0, tokens) }) {
      return LibrarySearchSnippet(text: value, matches: matchRanges(value, tokens), source: source)
    }
  }
  guard let description = nonblank(item.description) else { return nil }
  let sentences = descriptionSentences(description)
  guard
    let sentence = sentences.first(where: { holdsAll($0, tokens) })
      ?? sentences.first(where: { sentence in
        tokens.contains { literalContains(searchKey(sentence), $0) }
      })
  else { return nil }
  let shown = aroundFirstMatch(sentence, tokens)
  return LibrarySearchSnippet(
    text: shown, matches: matchRanges(shown, tokens), source: .DESCRIPTION)
}
public func librarySearchTagSuggestions(
  _ items: [ReadableItem], _ query: String, _ sorting: LibraryTagSorting, limit: Int = 6,
  panels: [LibraryFilterPanel]? = nil
) throws -> [LibrarySearchTagSuggestion] {
  let phrase = searchMatchTokens(query).joined(separator: " ")
  if phrase.utf16.count < 2 { return [] }
  guard limit >= 0 else { throw LibrarySearchError.negativeLimit }
  struct Key: Hashable {
    let row: LibraryBrowseRow
    let name: [UInt16]
  }
  let candidates: [LibraryBrowseRow] = [.SET_IN, .WHEN, .ABOUT, .GENRE, .MOOD, .SHELF]
  let rows = candidates.filter { row in
    guard let panels else { return true }
    return LibraryBrowseChip(row: row, value: "").filterPanel.map(panels.contains) == true
  }
  var order: [Key] = []
  var counts: [Key: (String, Int)] = [:]
  for item in items {
    // The reader typed on: another scan is on its way.
    try Task.checkCancellation()
    for row in rows {
      let values = item.libraryBrowseValues(row, sorting).filter { value in
        let key = searchKey(value)
        return literalPrefix(key, phrase) || literalContains(key, " " + phrase)
          || literalContains(key, "-" + phrase)
      }
      for value in distinctBy(values, { textKey(searchKey($0)) }) {
        let key = Key(row: row, name: textKey(searchKey(value)))
        if counts[key] == nil { order.append(key) }
        let old = counts[key] ?? (value, 0)
        counts[key] = (old.0, old.1 + 1)
      }
    }
  }
  func rank(_ value: String) -> Int {
    let key = searchKey(value)
    return textEquals(key, phrase) ? 0 : literalPrefix(key, phrase) ? 1 : 2
  }
  return Array(
    order.compactMap { key in
      counts[key].map {
        LibrarySearchTagSuggestion(chip: LibraryBrowseChip(row: key.row, value: $0.0), count: $0.1)
      }
    }
    .sorted { a, b in
      let x = rank(a.chip.value)
      let y = rank(b.chip.value)
      return x != y ? x < y : a.count > b.count
    }.prefix(limit))
}
// Ranges are half-open UTF-16 offsets, matching Kotlin's start-until-end, not Character indices.
private func matchRanges(_ text: String, _ tokens: [String]) -> [Range<Int>] {
  let key = searchKey(text) as NSString
  var ranges: [Range<Int>] = []
  for token in tokens {
    var start = 0
    while start <= key.length {
      let range = key.range(
        of: token, options: .literal, range: NSRange(location: start, length: key.length - start))
      if range.location == NSNotFound { break }
      ranges.append(range.location..<(range.location + range.length))
      start = range.location + range.length
    }
  }
  var merged: [Range<Int>] = []
  for range in ranges.sorted(by: { $0.lowerBound < $1.lowerBound }) {
    if let last = merged.last, range.lowerBound <= last.upperBound {
      merged[merged.count - 1] = last.lowerBound..<max(last.upperBound, range.upperBound)
    } else {
      merged.append(range)
    }
  }
  return merged
}
private func descriptionSentences(_ description: String) -> [String] {
  let units = Array(description.utf16)
  var result: [String] = []
  var start = 0
  let abbreviations: ModelStringSet = [
    "mr", "mrs", "ms", "dr", "st", "jr", "sr", "vs", "no", "vol",
  ]
  func slice(_ from: Int, _ to: Int) -> String {
    String(decoding: units[from..<to], as: UTF16.self)
  }
  for index in units.indices {
    let char = units[index]
    let atEnd = index + 1 >= units.count || kotlinWhitespace(units[index + 1])
    if [46, 33, 63].contains(char) && atEnd {
      let prefix = String(
        slice(start, index).reversed().drop(while: {
          $0.unicodeScalars.allSatisfy { $0.value <= 65535 && kotlinWhitespace(UInt16($0.value)) }
        }).reversed())
      let word = rootLower(prefix.components(separatedBy: " ").last ?? "")
      if char != 46 || !abbreviations.contains(word) {
        result.append(trimmed(slice(start, index + 1)))
        start = index + 1
      }
    }
  }
  if let tail = nonempty(trimmed(slice(start, units.count))) { result.append(tail) }
  return result.filter { !$0.isEmpty }
}
private func aroundFirstMatch(_ text: String, _ tokens: [String]) -> String {
  let units = Array(text.utf16)
  guard units.count > 220 else { return text }
  let key = searchKey(text) as NSString
  let first =
    tokens.compactMap { token -> Int? in
      let i = key.range(of: token, options: .literal).location
      return i == NSNotFound ? nil : i
    }.min() ?? 0
  var from = max(first - 70, 0)
  if from != 0, let space = units.indices.dropFirst(from).first(where: { units[$0] == 32 }),
    space < first
  {
    from = space
  }
  var to = min(from + 220, units.count)
  if to != units.count, let space = (0...to).last(where: { units[$0] == 32 }), space > first {
    to = space
  }
  return (from > 0 ? "…" : "") + trimmed(String(decoding: units[from..<to], as: UTF16.self))
    + (to < units.count ? "…" : "")
}

extension LibrarySearchSnippet {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.text) == textKey(rhs.text)
      && lhs.matches == rhs.matches
      && lhs.source == rhs.source
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.text))
    hasher.combine(self.matches)
    hasher.combine(self.source)
  }
}
