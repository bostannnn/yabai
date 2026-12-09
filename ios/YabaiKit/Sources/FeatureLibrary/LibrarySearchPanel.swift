import CoreModel

public enum LibrarySearchPanelOutcome: Hashable, Sendable {
  case Cancel
  case Open(ReadableItem)
  case ShowAll
  case FilterByTag(LibraryBrowseChip)
}
