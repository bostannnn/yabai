// Port of LibraryAlphabetRail.kt. Keep behavior aligned with Android.
import Foundation

public struct LibraryAlphabetBucket: Hashable, Sendable, ModelCopying {
  public var firstChar: String?
  public var count: Int

  public init(
    firstChar: String?,
    count: Int
  ) {
    self.firstChar = firstChar
    self.count = count
  }
}

public struct LibraryAlphabetSection: Hashable, Sendable, ModelCopying {
  public var letter: String
  public var itemOffset: Int

  public init(
    letter: String,
    itemOffset: Int
  ) {
    self.letter = letter
    self.itemOffset = itemOffset
  }
}
public func assembleLibraryAlphabetSections(_ buckets: [LibraryAlphabetBucket])
  -> [LibraryAlphabetSection]
{
  var offset = 0
  var offsets: ModelStringMap<Int> = [:]
  for bucket in buckets {
    if let first = bucket.firstChar?.utf16.first {
      let scalar = UnicodeScalar(first)
      let category = scalar?.properties.generalCategory
      let letter =
        category.map {
          [.uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter]
            .contains($0)
        } ?? false
      var label = "#"
      if letter, let scalar {
        let upper = rootUpper(String(scalar))
        let title = String(scalar).capitalized(with: Locale(identifier: "en_US_POSIX"))
        label = upper.utf16.count == 1 ? upper : title.utf16.count == 1 ? title : String(scalar)
      }
      if offsets[label] == nil { offsets[label] = offset }
    }
    offset = Int(Int32(truncatingIfNeeded: offset) &+ Int32(truncatingIfNeeded: bucket.count))
  }
  return offsets.map { LibraryAlphabetSection(letter: $0.key, itemOffset: $0.value) }.sorted {
    a, b in
    if (a.letter == "#") != (b.letter == "#") { return a.letter == "#" }
    return caseInsensitiveCompare(a.letter, b.letter) < 0
  }
}

extension LibraryAlphabetBucket {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.firstChar.map(textKey) == rhs.firstChar.map(textKey)
      && lhs.count == rhs.count
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.firstChar.map(textKey))
    hasher.combine(self.count)
  }
}
extension LibraryAlphabetSection {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.letter) == textKey(rhs.letter)
      && lhs.itemOffset == rhs.itemOffset
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.letter))
    hasher.combine(self.itemOffset)
  }
}
