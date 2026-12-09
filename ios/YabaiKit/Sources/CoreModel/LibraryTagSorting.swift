// Port of LibraryTagSorting.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryTagField: String, CaseIterable, Sendable, Hashable {
  case TAG, LOCATION
}

public struct LibraryTagChoice: Hashable, Sendable, ModelCopying {
  public var kind: LibraryTagKind
  public var region: LibraryPlaceRegion?

  public init(
    kind: LibraryTagKind,
    region: LibraryPlaceRegion? = nil
  ) {
    self.kind = kind
    self.region = region
  }
}

public struct LibraryTagSortChange: Hashable, Sendable, ModelCopying {
  public var field: LibraryTagField
  public var name: String
  public var choice: LibraryTagChoice

  public init(
    field: LibraryTagField,
    name: String,
    choice: LibraryTagChoice
  ) {
    self.field = field
    self.name = name
    self.choice = choice
  }
}

public struct LibraryTagSorting: Hashable, Sendable, ModelCopying {
  public var tags: ModelStringMap<LibraryTagChoice>
  public var locationRegions: ModelStringMap<LibraryPlaceRegion>

  public init(
    tags: ModelStringMap<LibraryTagChoice> = [:],
    locationRegions: ModelStringMap<LibraryPlaceRegion> = [:]
  ) {
    self.tags = tags
    self.locationRegions = locationRegions
  }
}

public struct LibraryTagEntry: Hashable, Sendable, ModelCopying {
  public var field: LibraryTagField
  public var name: String
  public var count: Int
  public var choice: LibraryTagChoice?
  public var guess: LibraryTagChoice?

  public init(
    field: LibraryTagField,
    name: String,
    count: Int,
    choice: LibraryTagChoice?,
    guess: LibraryTagChoice?
  ) {
    self.field = field
    self.name = name
    self.count = count
    self.choice = choice
    self.guess = guess
  }
}
public func libraryTagKey(_ name: String) -> String { rootLower(trimmed(name)) }
extension LibraryTagSorting {
  public func kindOf(_ tag: String) -> LibraryTagKind { tags[libraryTagKey(tag)]?.kind ?? .THEME }
  public func regionOfTag(_ tag: String) -> LibraryPlaceRegion {
    tags[libraryTagKey(tag)]?.region ?? .ELSEWHERE
  }
  public func regionOfLocation(_ name: String) -> LibraryPlaceRegion {
    locationRegions[libraryTagKey(name)] ?? .ELSEWHERE
  }
  public func choiceOf(_ field: LibraryTagField, _ name: String) -> LibraryTagChoice? {
    field == .TAG
      ? tags[libraryTagKey(name)]
      : locationRegions[libraryTagKey(name)].map { LibraryTagChoice(kind: .PLACE, region: $0) }
  }
  public var hasPlacesOrTimes: Bool { tags.values.contains { $0.kind != .THEME } }
  public func with(_ changes: [LibraryTagSortChange]) -> LibraryTagSorting {
    var result = self
    for change in changes {
      let key = libraryTagKey(change.name)
      if change.field == .TAG {
        result.tags[key] =
          change.choice.kind == .PLACE ? change.choice : change.choice.copy { $0.region = nil }
      } else {
        result.locationRegions[key] = change.choice.region ?? .ELSEWHERE
      }
    }
    return result
  }
}
extension LibraryTagEntry {
  public var isNew: Bool { choice == nil }
  public var shownAs: LibraryTagChoice {
    choice
      ?? (field == .TAG
        ? LibraryTagChoice(kind: .THEME) : LibraryTagChoice(kind: .PLACE, region: .ELSEWHERE))
  }
  public var proposed: LibraryTagChoice { choice ?? guess ?? shownAs }
  public func acceptChange() -> LibraryTagSortChange {
    LibraryTagSortChange(field: field, name: name, choice: guess ?? shownAs)
  }
}
public func libraryTagEntries(_ items: [ReadableItem], _ sorting: LibraryTagSorting)
  -> [LibraryTagEntry]
{
  struct Key: Hashable {
    let field: LibraryTagField
    let text: [UInt16]
  }
  var order: [Key] = []
  var counts: [Key: (String, Int)] = [:]
  for item in items {
    let facets = item.facetMetadata()
    for (field, values) in [(LibraryTagField.TAG, facets.tags), (.LOCATION, facets.locations)] {
      for value in distinctBy(values, { textKey(libraryTagKey($0)) }) {
        let key = Key(field: field, text: textKey(libraryTagKey(value)))
        if counts[key] == nil { order.append(key) }
        let old = counts[key] ?? (value, 0)
        counts[key] = (old.0, old.1 + 1)
      }
    }
  }
  return order.compactMap { key in
    counts[key].map { name, count in
      LibraryTagEntry(
        field: key.field, name: name, count: count, choice: sorting.choiceOf(key.field, name),
        guess: key.field == .TAG
          ? libraryTagGuess(name)
          : libraryPlaceRegionGuess(name).map { LibraryTagChoice(kind: .PLACE, region: $0) })
    }
  }.sorted { a, b in
    a.count != b.count ? a.count > b.count : textLess(libraryTagKey(a.name), libraryTagKey(b.name))
  }
}

extension LibraryTagSortChange {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.field == rhs.field
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.choice == rhs.choice
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.field)
    hasher.combine(textKey(self.name))
    hasher.combine(self.choice)
  }
}
extension LibraryTagSorting {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.tags == rhs.tags
      && lhs.locationRegions == rhs.locationRegions
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.tags)
    hasher.combine(self.locationRegions)
  }
}
extension LibraryTagEntry {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.field == rhs.field
      && textKey(lhs.name) == textKey(rhs.name)
      && lhs.count == rhs.count
      && lhs.choice == rhs.choice
      && lhs.guess == rhs.guess
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.field)
    hasher.combine(textKey(self.name))
    hasher.combine(self.count)
    hasher.combine(self.choice)
    hasher.combine(self.guess)
  }
}
