// Port of SourceCapability.kt. Adapter capabilities, not all server features.
public enum SourceCapability: String, CaseIterable, Hashable, Sendable {
  case LIBRARY_LIST, FAST_SYNC, COMIC_PAGE_STREAMING, SERVER_COLLECTIONS, SERVER_SHELVES, SMART_SHELVES, READING_LISTS, WANT_TO_READ, JOURNAL_SESSION_PUSH, BOOK_DESCRIPTIONS, PROGRESS_SYNC
}
