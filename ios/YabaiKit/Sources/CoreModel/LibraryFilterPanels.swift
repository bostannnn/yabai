// Port of LibraryFilterPanels.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryFilterPanel: String, CaseIterable, Sendable, Hashable {
  case Format, Library, Location, ReadingStatus, Pages, Author, Series, Publisher, Genre, Tag,
    Language, SetIn, When, Mood
  public var label: String {
    switch self {
    case .Format: "Format"
    case .Library: "Library"
    case .Location: "Location"
    case .ReadingStatus: "Reading status"
    case .Pages: "Pages"
    case .Author: "Author"
    case .Series: "Series"
    case .Publisher: "Publisher"
    case .Genre: "Genre"
    case .Tag: "About"
    case .Language: "Language"
    case .SetIn: "Set in"
    case .When: "When"
    case .Mood: "Mood"
    }
  }
}

public enum LibraryFilterGroup: String, CaseIterable, Sendable, Hashable {
  case WhichBooks, WhatKind, WhoWhereWhen, Length
  public var label: String {
    switch self {
    case .WhichBooks: "Which books"
    case .WhatKind: "What kind"
    case .WhoWhereWhen: "Who, where, when"
    case .Length: "Length"
    }
  }
}
extension LibraryFilterPanel {
  public var group: LibraryFilterGroup {
    switch self {
    case .Library, .ReadingStatus, .Language, .Format, .Location: .WhichBooks
    case .Genre, .Tag, .Mood: .WhatKind
    case .Author, .Series, .SetIn, .When, .Publisher: .WhoWhereWhen
    case .Pages: .Length
    }
  }
}
public func availableLibraryFilterPanels(_ sourceType: SourceType) -> [LibraryFilterPanel] {
  sourceType.profile.filterPanels
}

let ComicLibraryFilterPanels: [LibraryFilterPanel] = [
  .Library, .ReadingStatus, .Language, .Format, .Location, .Genre, .Tag, .Series, .SetIn, .When,
  .Publisher, .Pages,
]
public let AllLibraryFilterPanels: [LibraryFilterPanel] = [
  .Library, .ReadingStatus, .Language, .Format, .Location, .Genre, .Tag, .Mood, .Author,
  .Series, .SetIn, .When, .Publisher, .Pages,
]
let LocalLibraryFilterPanels: [LibraryFilterPanel] = [
  .Library, .ReadingStatus, .Format, .Location, .Author, .Series, .Pages,
]

public func defaultVisibleLibraryFilterPanels(_ sourceType: SourceType) -> [LibraryFilterPanel] {
  availableLibraryFilterPanels(sourceType)
}
public func resolveLibraryFilterPanels(
  sourceType: SourceType, preferredPanels: [LibraryFilterPanel]?
) -> [LibraryFilterPanel] {
  let available = availableLibraryFilterPanels(sourceType)
  let resolved = distinctBy((preferredPanels ?? []).filter { available.contains($0) }, { $0 })
  return resolved.isEmpty ? defaultVisibleLibraryFilterPanels(sourceType) : resolved
}
