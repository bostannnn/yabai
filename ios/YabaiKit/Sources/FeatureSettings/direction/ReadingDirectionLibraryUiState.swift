import CoreModel
import FeatureReaderPreferences

public struct ReadingDirectionLibraryUiState: Hashable, Sendable {
  public var libraryId: String
  public var title: String
  public var direction: ComicReadingDirection
  public init(
    libraryId: String,
    title: String,
    direction: ComicReadingDirection
  ) {
    self.libraryId = libraryId
    self.title = title
    self.direction = direction
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.direction == rhs.direction
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.title))
    hasher.combine(self.direction)
  }
}
