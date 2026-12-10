package com.example.unifiedreader

/** Features supported by this app's server adapter, not every feature the server itself offers. */
enum class SourceCapability {
    LIBRARY_LIST,
    /** A lighter refresh path than Settings' full sync (including Grimmory's selective history refresh). */
    FAST_SYNC,
    COMIC_PAGE_STREAMING,
    SERVER_COLLECTIONS,
    SERVER_SHELVES,
    SMART_SHELVES,
    READING_LISTS,
    WANT_TO_READ,
    JOURNAL_SESSION_PUSH,
    /** Descriptions supplied in the catalog or fetched separately. */
    BOOK_DESCRIPTIONS,
    PROGRESS_SYNC,
}
