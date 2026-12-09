import CoreModel
import FeatureReaderPreferences

public struct ReaderModeLibraryUiState: Hashable, Sendable {
  public var libraryId: String
  public var title: String
  public var mode: ComicReaderMode
  public init(
    libraryId: String,
    title: String,
    mode: ComicReaderMode
  ) {
    self.libraryId = libraryId
    self.title = title
    self.mode = mode
  }
  public static func == (lhs: Self, rhs: Self) -> Bool {
    textKey(lhs.libraryId) == textKey(rhs.libraryId)
      && textKey(lhs.title) == textKey(rhs.title)
      && lhs.mode == rhs.mode
  }
  public func hash(into hasher: inout Hasher) {
    hasher.combine(textKey(self.libraryId))
    hasher.combine(textKey(self.title))
    hasher.combine(self.mode)
  }
}
