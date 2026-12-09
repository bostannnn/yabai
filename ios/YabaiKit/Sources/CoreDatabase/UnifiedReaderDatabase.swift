import Foundation
import GRDB

/// iOS starts at Room v37's shape, with its own migration history.
public enum UnifiedReaderDatabase {
  public static let migrationStatements: [String] = [
    "CREATE TABLE IF NOT EXISTS `libraries` (`id` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `title` TEXT NOT NULL, `remoteId` TEXT, `contentType` TEXT NOT NULL, PRIMARY KEY(`id`))",
    "CREATE TABLE IF NOT EXISTS `remote_library_cache_entries` (`sourceType` TEXT NOT NULL, `baseUrl` TEXT NOT NULL, `username` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `title` TEXT NOT NULL, `remoteId` TEXT, `contentType` TEXT NOT NULL, PRIMARY KEY(`sourceType`, `baseUrl`, `username`, `libraryId`))",
    "CREATE INDEX IF NOT EXISTS `index_remote_library_cache_entries_sourceType_baseUrl_username` ON `remote_library_cache_entries` (`sourceType`, `baseUrl`, `username`)",
    "CREATE TABLE IF NOT EXISTS `readable_items` (`id` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `remoteId` TEXT, `isLocalImport` INTEGER NOT NULL, `remoteFileId` TEXT, `remoteFileType` TEXT, `title` TEXT NOT NULL, `format` TEXT NOT NULL, `kind` TEXT NOT NULL, `pageCount` INTEGER, `coverUrl` TEXT, `seriesCoverUrl` TEXT DEFAULT NULL, `description` TEXT, `addedAtEpochMillis` INTEGER, `publishedYear` INTEGER DEFAULT NULL, `bookAuthor` TEXT, `bookAuthorsJson` TEXT, `bookSeriesName` TEXT, `bookPublishersJson` TEXT, `bookGenresJson` TEXT, `bookTagsJson` TEXT, `bookLanguagesJson` TEXT, `bookMoodsJson` TEXT DEFAULT NULL, `comicSeries` TEXT, `comicIssueTitle` TEXT, `comicVolume` TEXT, `comicIssueNumber` TEXT, `comicWritersJson` TEXT DEFAULT NULL, `comicPencillersJson` TEXT DEFAULT NULL, `comicPublishersJson` TEXT, `comicGenresJson` TEXT, `comicTagsJson` TEXT, `comicLanguagesJson` TEXT, `comicLocationsJson` TEXT DEFAULT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`id`))",
    "CREATE INDEX IF NOT EXISTS `index_readable_items_libraryId` ON `readable_items` (`libraryId`)",
    "CREATE INDEX IF NOT EXISTS `index_readable_items_sourceType` ON `readable_items` (`sourceType`)",
    "CREATE TABLE IF NOT EXISTS `reading_progress` (`itemId` TEXT NOT NULL, `locatorType` TEXT NOT NULL, `page` INTEGER, `cfi` TEXT, `percent` REAL, `isFinished` INTEGER NOT NULL, `isExplicitUnreadReset` INTEGER NOT NULL DEFAULT 0, `syncState` TEXT NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(`itemId`))",
    "CREATE TABLE IF NOT EXISTS `imported_comic_archives` (`itemId` TEXT NOT NULL, `documentUri` TEXT NOT NULL, `displayName` TEXT NOT NULL, `title` TEXT NOT NULL, `coverFileName` TEXT, `format` TEXT NOT NULL, `pageCount` INTEGER NOT NULL, `pageEntryNamesJson` TEXT NOT NULL, `author` TEXT, `series` TEXT, `issueTitle` TEXT, `volume` TEXT, `issueNumber` TEXT, `updatedAtEpochMillis` INTEGER NOT NULL, `summary` TEXT, PRIMARY KEY(`itemId`))",
    "CREATE TABLE IF NOT EXISTS `reader_session_state` (`itemId` TEXT NOT NULL, `page` INTEGER, `pageCount` INTEGER, `readingDirection` TEXT NOT NULL, `pageFitMode` TEXT NOT NULL, `spreadMode` TEXT NOT NULL, `preferencesJson` TEXT NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`itemId`))",
    "CREATE TABLE IF NOT EXISTS `download_queue_entries` (`id` TEXT NOT NULL, `selectedItemId` TEXT NOT NULL, `selectedItemTitle` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `actionItemsEncoded` TEXT NOT NULL, `trackedItemIdsEncoded` TEXT NOT NULL, `completedItemIdsEncoded` TEXT NOT NULL, `status` TEXT NOT NULL, `currentItemId` TEXT, `currentItemTitle` TEXT, `errorMessage` TEXT, `createdAtEpochMillis` INTEGER NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, `completedAtEpochMillis` INTEGER, PRIMARY KEY(`id`))",
    "CREATE INDEX IF NOT EXISTS `index_download_queue_entries_status` ON `download_queue_entries` (`status`)",
    "CREATE INDEX IF NOT EXISTS `index_download_queue_entries_createdAtEpochMillis` ON `download_queue_entries` (`createdAtEpochMillis`)",
    "CREATE TABLE IF NOT EXISTS `journal_reading_events` (`id` TEXT NOT NULL, `itemId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `itemTitle` TEXT NOT NULL, `coverUrl` TEXT, `itemKind` TEXT NOT NULL, `format` TEXT NOT NULL, `eventType` TEXT NOT NULL, `fromPercent` REAL, `toPercent` REAL, `fromPage` INTEGER, `toPage` INTEGER, `pageCount` INTEGER, `occurredAtEpochMillis` INTEGER NOT NULL, `remoteEventId` TEXT, `remoteUpdatedAtEpochMillis` INTEGER, `syncState` TEXT NOT NULL DEFAULT 'CLEAN', PRIMARY KEY(`id`))",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_events_itemId` ON `journal_reading_events` (`itemId`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_events_occurredAtEpochMillis` ON `journal_reading_events` (`occurredAtEpochMillis`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_events_sourceType_syncState` ON `journal_reading_events` (`sourceType`, `syncState`)",
    "CREATE TABLE IF NOT EXISTS `journal_reading_sessions` (`id` TEXT NOT NULL, `itemId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `itemTitle` TEXT NOT NULL, `coverUrl` TEXT, `itemKind` TEXT NOT NULL, `format` TEXT NOT NULL, `mediaType` TEXT NOT NULL, `startedAtEpochMillis` INTEGER NOT NULL, `endedAtEpochMillis` INTEGER NOT NULL, `durationMillis` INTEGER NOT NULL, `fromPercent` REAL, `toPercent` REAL, `fromPage` INTEGER, `toPage` INTEGER, `pageCount` INTEGER, `remoteSessionId` TEXT, `remoteUpdatedAtEpochMillis` INTEGER, `syncState` TEXT NOT NULL DEFAULT 'CLEAN', PRIMARY KEY(`id`))",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_sessions_itemId` ON `journal_reading_sessions` (`itemId`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_sessions_sourceType` ON `journal_reading_sessions` (`sourceType`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_sessions_startedAtEpochMillis` ON `journal_reading_sessions` (`startedAtEpochMillis`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_sessions_endedAtEpochMillis` ON `journal_reading_sessions` (`endedAtEpochMillis`)",
    "CREATE INDEX IF NOT EXISTS `index_journal_reading_sessions_sourceType_syncState` ON `journal_reading_sessions` (`sourceType`, `syncState`)",
    "CREATE TABLE IF NOT EXISTS `item_journal_entries` (`itemId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `itemTitle` TEXT NOT NULL, `coverUrl` TEXT, `itemKind` TEXT NOT NULL, `format` TEXT NOT NULL, `rating` INTEGER, `reviewText` TEXT NOT NULL, `reviewedAtEpochMillis` INTEGER, `updatedAtEpochMillis` INTEGER NOT NULL, `remoteEntryId` TEXT, `remoteReviewNoteId` TEXT, `remoteUpdatedAtEpochMillis` INTEGER, `syncState` TEXT NOT NULL DEFAULT 'CLEAN', PRIMARY KEY(`itemId`))",
    "CREATE INDEX IF NOT EXISTS `index_item_journal_entries_sourceType` ON `item_journal_entries` (`sourceType`)",
    "CREATE INDEX IF NOT EXISTS `index_item_journal_entries_updatedAtEpochMillis` ON `item_journal_entries` (`updatedAtEpochMillis`)",
    "CREATE INDEX IF NOT EXISTS `index_item_journal_entries_sourceType_syncState` ON `item_journal_entries` (`sourceType`, `syncState`)",
    "CREATE TABLE IF NOT EXISTS `remote_catalog_sync_groups` (`sourceType` TEXT NOT NULL, `groupId` TEXT NOT NULL, `libraryId` TEXT, `fingerprint` TEXT NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`sourceType`, `groupId`))",
    "CREATE INDEX IF NOT EXISTS `index_remote_catalog_sync_groups_sourceType` ON `remote_catalog_sync_groups` (`sourceType`)",
    "CREATE TABLE IF NOT EXISTS `library_grid_roots` (`id` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `remoteId` TEXT, `isLocalImport` INTEGER NOT NULL, `remoteFileId` TEXT, `remoteFileType` TEXT, `title` TEXT NOT NULL, `format` TEXT NOT NULL, `kind` TEXT NOT NULL, `pageCount` INTEGER, `coverUrl` TEXT, `seriesCoverUrl` TEXT, `description` TEXT, `addedAtEpochMillis` INTEGER, `issueCount` INTEGER, `bookAuthor` TEXT, `bookAuthorsJson` TEXT, `bookSeriesName` TEXT, `bookPublishersJson` TEXT, `bookGenresJson` TEXT, `bookTagsJson` TEXT, `bookLanguagesJson` TEXT, `comicSeries` TEXT, `comicIssueTitle` TEXT, `comicVolume` TEXT, `comicIssueNumber` TEXT, `comicWritersJson` TEXT, `comicPencillersJson` TEXT, `comicPublishersJson` TEXT, `comicGenresJson` TEXT, `comicTagsJson` TEXT, `comicLanguagesJson` TEXT, `sortTitleKey` TEXT, `sortAuthorKey` TEXT, `sortSeriesKey` TEXT, PRIMARY KEY(`id`))",
    "CREATE INDEX IF NOT EXISTS `index_library_grid_roots_sourceType` ON `library_grid_roots` (`sourceType`)",
    "CREATE TABLE IF NOT EXISTS `library_root_facets` (`rootId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `dimension` TEXT NOT NULL, `value` TEXT NOT NULL, PRIMARY KEY(`rootId`, `dimension`, `value`))",
    "CREATE INDEX IF NOT EXISTS `index_library_root_facets_sourceType_dimension` ON `library_root_facets` (`sourceType`, `dimension`)",
    "CREATE INDEX IF NOT EXISTS `index_library_root_facets_libraryId` ON `library_root_facets` (`libraryId`)",
    "CREATE TABLE IF NOT EXISTS `library_root_members` (`rootId` TEXT NOT NULL, `itemId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, PRIMARY KEY(`rootId`, `itemId`))",
    "CREATE INDEX IF NOT EXISTS `index_library_root_members_itemId` ON `library_root_members` (`itemId`)",
    "CREATE INDEX IF NOT EXISTS `index_library_root_members_libraryId` ON `library_root_members` (`libraryId`)",
    "CREATE TABLE IF NOT EXISTS `item_details` (`itemId` TEXT NOT NULL, `description` TEXT, `updatedAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`itemId`))",
    "CREATE TABLE IF NOT EXISTS `user_lists` (`id` TEXT NOT NULL, `name` TEXT NOT NULL, `description` TEXT, `kind` TEXT NOT NULL, `orderMode` TEXT NOT NULL, `hideFinished` INTEGER NOT NULL, `createdAtEpochMillis` INTEGER NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, `lastOpenedAtEpochMillis` INTEGER NOT NULL, `keepNextDownloaded` INTEGER NOT NULL DEFAULT 0, `smartFilter` TEXT, PRIMARY KEY(`id`))",
    "CREATE TABLE IF NOT EXISTS `user_list_entries` (`listId` TEXT NOT NULL, `itemId` TEXT NOT NULL, `position` INTEGER NOT NULL, `addedAtEpochMillis` INTEGER NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, `itemTitle` TEXT NOT NULL, `itemPrimaryText` TEXT, `itemSecondaryText` TEXT, `coverUrl` TEXT, `itemKind` TEXT NOT NULL, `format` TEXT NOT NULL, PRIMARY KEY(`listId`, `itemId`))",
    "CREATE INDEX IF NOT EXISTS `index_user_list_entries_itemId` ON `user_list_entries` (`itemId`)",
    "CREATE TABLE IF NOT EXISTS `server_lists` (`id` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `kind` TEXT NOT NULL, `remoteId` TEXT NOT NULL, `name` TEXT NOT NULL, `icon` TEXT, `iconType` TEXT, `isPublic` INTEGER NOT NULL, `isOwned` INTEGER NOT NULL, `remoteSortField` TEXT, `remoteItemCount` INTEGER NOT NULL, `orderMode` TEXT NOT NULL, `hideFinished` INTEGER NOT NULL, `syncedAtEpochMillis` INTEGER NOT NULL, `rules` TEXT, `startYear` INTEGER, `endYear` INTEGER, PRIMARY KEY(`id`))",
    "CREATE TABLE IF NOT EXISTS `server_list_items` (`listId` TEXT NOT NULL, `itemId` TEXT NOT NULL, `position` INTEGER NOT NULL, PRIMARY KEY(`listId`, `itemId`))",
    "CREATE INDEX IF NOT EXISTS `index_server_list_items_itemId` ON `server_list_items` (`itemId`)",
    "CREATE TABLE IF NOT EXISTS `finished_lists` (`id` TEXT NOT NULL, `listId` TEXT NOT NULL, `name` TEXT NOT NULL, `startedAtEpochMillis` INTEGER NOT NULL, `finishedAtEpochMillis` INTEGER NOT NULL, `bookCount` INTEGER NOT NULL, `seriesCount` INTEGER NOT NULL, `readMillis` INTEGER NOT NULL, `itemIds` TEXT NOT NULL, PRIMARY KEY(`id`))",
    "CREATE TABLE IF NOT EXISTS `library_tag_choices` (`sourceType` TEXT NOT NULL, `field` TEXT NOT NULL, `tagKey` TEXT NOT NULL, `kind` TEXT NOT NULL, `region` TEXT, `chosenAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`sourceType`, `field`, `tagKey`))",
    "CREATE TABLE IF NOT EXISTS `list_preferences` (`listId` TEXT NOT NULL, `pinnedAtEpochMillis` INTEGER, `hidden` INTEGER NOT NULL, `openedAtEpochMillis` INTEGER NOT NULL, PRIMARY KEY(`listId`))",
    "CREATE TABLE IF NOT EXISTS `list_settings` (`key` TEXT NOT NULL, `value` TEXT NOT NULL, PRIMARY KEY(`key`))",
  ]

  public static var migrator: DatabaseMigrator {
    var migrator = DatabaseMigrator()
    migrator.registerMigration("v1") { db in
      for sql in migrationStatements { try db.execute(sql: sql) }
    }
    return migrator
  }
}

public enum UnifiedReaderDatabaseFactory {
  public static func create(at url: URL) throws -> DatabasePool {
    guard url.isFileURL else { throw DatabaseOpenError.expectedFileURL }
    // DatabasePool uses WAL by default. The caller owns the location and lifetime.
    let database = try DatabasePool(path: url.path)
    try UnifiedReaderDatabase.migrator.migrate(database)
    return database
  }

  public static func inMemory() throws -> DatabaseQueue {
    let database = try DatabaseQueue()
    try UnifiedReaderDatabase.migrator.migrate(database)
    return database
  }
}

public enum DatabaseOpenError: Error { case expectedFileURL }
