package com.example.unifiedreader.core.database.dao

/** Shared by Room's compile-time queries and the content-filtered grid query. */
internal object LibraryGridSql {
    const val TITLE = "r.title COLLATE NOCASE ASC"
    const val DATE_ADDED = "r.addedAtEpochMillis DESC, $TITLE"
    const val LAST_READ = "lr.lastReadAt IS NULL, lr.lastReadAt DESC, $TITLE"

    private const val LAST_READ_START = """
        LEFT JOIN (
            SELECT m.rootId AS rootId, MAX(p.updatedAtEpochMillis) AS lastReadAt
            FROM library_root_members m
            INNER JOIN reading_progress p ON p.itemId = m.itemId
            WHERE """
    private const val LAST_READ_END = """p.isExplicitUnreadReset = 0
            GROUP BY m.rootId
        ) lr ON lr.rootId = r.id"""

    // Only the filtered query binds a source inside the member aggregation.
    const val FILTERED_LAST_READ_JOIN = LAST_READ_START + "m.sourceType = ? AND " + LAST_READ_END

    const val ROOTS = "FROM library_grid_roots r WHERE r.sourceType = :sourceType"
    const val ROOTS_WITH_LAST_READ =
        "FROM library_grid_roots r" + LAST_READ_START + LAST_READ_END + " WHERE r.sourceType = :sourceType"
}
