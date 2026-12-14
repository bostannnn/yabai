// Port of LibraryRootFacets.kt. Keep behavior aligned with Android.
import Foundation

public enum LibraryFacetDimension: String, CaseIterable, Sendable, Hashable {
  case FORMAT, LIBRARY, AUTHOR, SERIES, PUBLISHER, GENRE, TAG, LANGUAGE
}

public struct LibraryRootFacetEntry: Hashable, Sendable, ModelCopying {
  public var dimension: LibraryFacetDimension
  public var value: String

  public init(
    dimension: LibraryFacetDimension,
    value: String
  ) {
    self.dimension = dimension
    self.value = value
  }
}
extension ReadableItem {
  public func libraryRootFacetEntries() -> [LibraryRootFacetEntry] {
    let f = facetMetadata()
    var result = [
      LibraryRootFacetEntry(dimension: .FORMAT, value: format.rawValue),
      LibraryRootFacetEntry(dimension: .LIBRARY, value: libraryId),
    ]
    for (dimension, values) in [
      (LibraryFacetDimension.AUTHOR, f.authors), (.SERIES, f.series), (.PUBLISHER, f.publishers),
      (.GENRE, f.genres), (.TAG, f.tags), (.LANGUAGE, f.languages),
    ] {
      result += values.map { LibraryRootFacetEntry(dimension: dimension, value: $0) }
    }
    return result
  }
}

extension LibraryRootFacetEntry {
  public static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.dimension == rhs.dimension
      && textKey(lhs.value) == textKey(rhs.value)
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(self.dimension)
    hasher.combine(textKey(self.value))
  }
}
