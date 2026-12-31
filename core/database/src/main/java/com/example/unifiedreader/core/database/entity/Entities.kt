package com.example.unifiedreader.core.database.entity

import androidx.room.Entity
import androidx.room.ColumnInfo
import androidx.room.Index
import androidx.room.PrimaryKey

@Entity(tableName = "libraries")
data class LibraryEntity(
    @PrimaryKey val id: String,
    val sourceType: String,
    val title: String,
    val remoteId: String?,
    val contentType: String,
)

@Entity(
    tableName = "remote_library_cache_entries",
    primaryKeys = ["sourceType", "baseUrl", "username", "libraryId"],
    indices = [
        Index(value = ["sourceType", "baseUrl", "username"]),
    ],
)
data class RemoteLibraryCacheEntity(
    val sourceType: String,
    val baseUrl: String,
    val username: String,
    val libraryId: String,
    val title: String,
    val remoteId: String?,
    val contentType: String,
)

@Entity(
    tableName = "remote_catalog_sync_groups",
    primaryKeys = ["sourceType", "groupId"],
    indices = [
        Index(value = ["sourceType"]),
    ],
)
data class RemoteCatalogSyncGroupEntity(
    val sourceType: String,
    val groupId: String,
    val libraryId: String?,
    val fingerprint: String,
    val updatedAtEpochMillis: Long,
)

@Entity(
    tableName = "readable_items",
    indices = [
        Index(value = ["libraryId"]),
        Index(value = ["sourceType"]),
    ],
)
data class ReadableItemEntity(
    @PrimaryKey override val id: String,
    override val sourceType: String,
    override val libraryId: String,
    override val remoteId: String?,
    override val isLocalImport: Boolean,
    override val remoteFileId: String?,
    override val remoteFileType: String?,
    override val title: String,
    override val format: String,
    override val kind: String,
    override val pageCount: Int?,
    override val coverUrl: String?,
    @ColumnInfo(defaultValue = "NULL") override val seriesCoverUrl: String? = null,
    override val description: String?,
    override val addedAtEpochMillis: Long?,
    @ColumnInfo(defaultValue = "NULL") val publishedYear: Int? = null,
    override val bookAuthor: String?,
    override val bookAuthorsJson: String?,
    override val bookSeriesName: String?,
    override val bookPublishersJson: String?,
    override val bookGenresJson: String?,
    override val bookTagsJson: String?,
    override val bookLanguagesJson: String?,
    @ColumnInfo(defaultValue = "NULL") val bookMoodsJson: String? = null,
    override val comicSeries: String?,
    override val comicIssueTitle: String?,
    override val comicVolume: String?,
    override val comicIssueNumber: String?,
    @ColumnInfo(defaultValue = "NULL") override val comicWritersJson: String? = null,
    @ColumnInfo(defaultValue = "NULL") override val comicPencillersJson: String? = null,
    override val comicPublishersJson: String?,
    override val comicGenresJson: String?,
    override val comicTagsJson: String?,
    override val comicLanguagesJson: String?,
    @ColumnInfo(defaultValue = "NULL") val comicLocationsJson: String? = null,
    val updatedAtEpochMillis: Long,
) : CatalogItemColumns

data class ReadableItemLibraryEntity(
    override val id: String,
    override val sourceType: String,
    override val libraryId: String,
    override val remoteId: String?,
    override val isLocalImport: Boolean,
    override val remoteFileId: String?,
    override val remoteFileType: String?,
    override val title: String,
    override val format: String,
    override val kind: String,
    override val pageCount: Int?,
    override val coverUrl: String?,
    override val seriesCoverUrl: String? = null,
    override val description: String?,
    override val addedAtEpochMillis: Long?,
    val publishedYear: Int? = null,
    override val bookAuthor: String?,
    override val bookAuthorsJson: String?,
    override val bookSeriesName: String?,
    override val bookPublishersJson: String?,
    override val bookGenresJson: String?,
    override val bookTagsJson: String?,
    override val bookLanguagesJson: String?,
    val bookMoodsJson: String? = null,
    override val comicSeries: String?,
    override val comicIssueTitle: String?,
    override val comicVolume: String?,
    override val comicIssueNumber: String?,
    override val comicWritersJson: String? = null,
    override val comicPencillersJson: String? = null,
    override val comicPublishersJson: String?,
    override val comicGenresJson: String?,
    override val comicTagsJson: String?,
    override val comicLanguagesJson: String?,
    val comicLocationsJson: String? = null,
) : CatalogItemColumns

/**
 * What a server says about one book beyond its catalog entry, asked for when its page opens:
 * Grimmory's catalog leaves descriptions out, and Kavita keeps most of them on the series. Kept
 * apart from `readable_items` so the next catalog sync does not wipe it.
 */
@Entity(tableName = "item_details")
data class ItemDetailsEntity(
    @PrimaryKey val itemId: String,
    /** Null when the server has none. */
    val description: String?,
    val updatedAtEpochMillis: Long,
)

/**
 * The minimal columns of `readable_items` the paged-window badge resolver needs for a bounded set of
 * series members: enough for series grouping (remoteFileType / comicSeries / title), progress
 * summaries (pageCount / format), and download-action resolution (format / kind / id / remoteFileId —
 * the downloaded-file name is `{id}-{remoteFileId}.{ext}`, so dropping remoteFileId makes the download
 * scan miss members' files). Deliberately omits the wide/expensive columns (the truncated description,
 * covers, all facet JSON) so scanning a window's members is cheap. Maps to a lightweight
 * [com.example.unifiedreader.core.model.ReadableItem] via `toDomain()`.
 */
data class LibraryMemberBadgeProjection(
    val id: String,
    val sourceType: String,
    val libraryId: String,
    val remoteId: String?,
    val remoteFileId: String?,
    val remoteFileType: String?,
    val comicSeries: String?,
    val title: String,
    val format: String,
    val kind: String,
    val pageCount: Int?,
)

/**
 * Persisted library grid "root" set per source: standalone items plus one synthetic series
 * container per series key (the derivation shared with feature:library's in-memory index via
 * core:model). The grid pages this table directly, so only the visible window is resident instead
 * of the whole catalog. Rebuilt from `readable_items` on catalog write; see
 * `RemoteCatalogDao.rebuildGridRootsForSourceType`.
 *
 * Columns mirror the `readable_items` grid projection (description already truncated at population
 * time) plus [issueCount], which series containers carry and standalone items leave null.
 */
@Entity(
    tableName = "library_grid_roots",
    indices = [
        Index(value = ["sourceType"]),
    ],
)
data class LibraryGridRootEntity(
    @PrimaryKey override val id: String,
    override val sourceType: String,
    override val libraryId: String,
    override val remoteId: String?,
    override val isLocalImport: Boolean,
    override val remoteFileId: String?,
    override val remoteFileType: String?,
    override val title: String,
    override val format: String,
    override val kind: String,
    override val pageCount: Int?,
    override val coverUrl: String?,
    override val seriesCoverUrl: String?,
    override val description: String?,
    override val addedAtEpochMillis: Long?,
    val issueCount: Int?,
    override val bookAuthor: String?,
    override val bookAuthorsJson: String?,
    override val bookSeriesName: String?,
    override val bookPublishersJson: String?,
    override val bookGenresJson: String?,
    override val bookTagsJson: String?,
    override val bookLanguagesJson: String?,
    override val comicSeries: String?,
    override val comicIssueTitle: String?,
    override val comicVolume: String?,
    override val comicIssueNumber: String?,
    override val comicWritersJson: String?,
    override val comicPencillersJson: String?,
    override val comicPublishersJson: String?,
    override val comicGenresJson: String?,
    override val comicTagsJson: String?,
    override val comicLanguagesJson: String?,
    // Precomputed case-folded ORDER BY keys so the rail sorts (Title/Author/Series) can page from SQL;
    // see ReadableItem.librarySortIndexKey. Null only for pre-v28 rows before the backfill.
    val sortTitleKey: String? = null,
    val sortAuthorKey: String? = null,
    val sortSeriesKey: String? = null,
) : CatalogItemColumns

/**
 * Normalized facet values for the grid roots in [LibraryGridRootEntity], one row per
 * (root, dimension, value). Lets filter facets be computed with `SELECT DISTINCT` aggregates instead
 * of scanning the whole in-memory catalog. Rebuilt alongside `library_grid_roots` on catalog write.
 * [dimension] is a [com.example.unifiedreader.core.model.LibraryFacetDimension] name.
 */
@Entity(
    tableName = "library_root_facets",
    primaryKeys = ["rootId", "dimension", "value"],
    indices = [
        Index(value = ["sourceType", "dimension"]),
        Index(value = ["libraryId"]),
    ],
)
data class LibraryRootFacetEntity(
    val rootId: String,
    val sourceType: String,
    val libraryId: String,
    val dimension: String,
    val value: String,
)

/**
 * Maps each grid root in [LibraryGridRootEntity] to the catalog item ids it represents: the root's
 * own id for a standalone item, or every issue id for a series container. Lets progress-driven
 * ordering (LAST_READ = MAX over members) and series membership be computed by joining
 * `reading_progress` in SQL. Rebuilt alongside `library_grid_roots` on catalog write.
 */
@Entity(
    tableName = "library_root_members",
    primaryKeys = ["rootId", "itemId"],
    indices = [
        Index(value = ["itemId"]),
        Index(value = ["libraryId"]),
    ],
)
data class LibraryRootMemberEntity(
    val rootId: String,
    val itemId: String,
    val sourceType: String,
    val libraryId: String,
)

@Entity(tableName = "reading_progress")
data class ReadingProgressEntity(
    @PrimaryKey val itemId: String,
    val locatorType: String,
    val page: Int?,
    val cfi: String?,
    val percent: Double?,
    val isFinished: Boolean,
    @ColumnInfo(defaultValue = "0") val isExplicitUnreadReset: Boolean,
    val syncState: String,
    @ColumnInfo(defaultValue = "0") val updatedAtEpochMillis: Long,
)

@Entity(tableName = "imported_comic_archives")
data class ImportedComicArchiveEntity(
    @PrimaryKey val itemId: String,
    val documentUri: String,
    val displayName: String,
    val title: String,
    val coverFileName: String?,
    val format: String,
    val pageCount: Int,
    val pageEntryNamesJson: String,
    val author: String?,
    val series: String?,
    val issueTitle: String?,
    val volume: String?,
    val issueNumber: String?,
    val updatedAtEpochMillis: Long,
    // The file's own description: an EPUB's `dc:description`, ComicInfo's `Summary`.
    val summary: String? = null,
)

@Entity(tableName = "reader_session_state")
data class ReaderSessionStateEntity(
    @PrimaryKey val itemId: String,
    val page: Int?,
    val pageCount: Int?,
    val readingDirection: String,
    val pageFitMode: String,
    val spreadMode: String,
    val preferencesJson: String,
    val updatedAtEpochMillis: Long,
)

@Entity(
    tableName = "download_queue_entries",
    indices = [
        Index(value = ["status"]),
        Index(value = ["createdAtEpochMillis"]),
    ],
)
data class DownloadQueueEntryEntity(
    @PrimaryKey val id: String,
    val selectedItemId: String,
    val selectedItemTitle: String,
    val sourceType: String,
    val actionItemsEncoded: String,
    val trackedItemIdsEncoded: String,
    val completedItemIdsEncoded: String,
    val status: String,
    val currentItemId: String?,
    val currentItemTitle: String?,
    val errorMessage: String?,
    val createdAtEpochMillis: Long,
    val updatedAtEpochMillis: Long,
    val completedAtEpochMillis: Long?,
)

@Entity(
    tableName = "journal_reading_events",
    indices = [
        Index(value = ["itemId"]),
        Index(value = ["occurredAtEpochMillis"]),
        Index(value = ["sourceType", "syncState"]),
    ],
)
data class JournalReadingEventEntity(
    @PrimaryKey val id: String,
    val itemId: String,
    val sourceType: String,
    val libraryId: String,
    val itemTitle: String,
    val coverUrl: String?,
    val itemKind: String,
    val format: String,
    val eventType: String,
    val fromPercent: Double?,
    val toPercent: Double?,
    val fromPage: Int?,
    val toPage: Int?,
    val pageCount: Int?,
    val occurredAtEpochMillis: Long,
    val remoteEventId: String? = null,
    val remoteUpdatedAtEpochMillis: Long? = null,
    @ColumnInfo(defaultValue = "'CLEAN'") val syncState: String = "CLEAN",
)

@Entity(
    tableName = "journal_reading_sessions",
    indices = [
        Index(value = ["itemId"]),
        Index(value = ["sourceType"]),
        Index(value = ["startedAtEpochMillis"]),
        Index(value = ["endedAtEpochMillis"]),
        Index(value = ["sourceType", "syncState"]),
    ],
)
data class JournalReadingSessionEntity(
    @PrimaryKey val id: String,
    val itemId: String,
    val sourceType: String,
    val libraryId: String,
    val itemTitle: String,
    val coverUrl: String?,
    val itemKind: String,
    val format: String,
    val mediaType: String,
    val startedAtEpochMillis: Long,
    val endedAtEpochMillis: Long,
    val durationMillis: Long,
    val fromPercent: Double?,
    val toPercent: Double?,
    val fromPage: Int?,
    val toPage: Int?,
    val pageCount: Int?,
    val remoteSessionId: String? = null,
    val remoteUpdatedAtEpochMillis: Long? = null,
    @ColumnInfo(defaultValue = "'CLEAN'") val syncState: String = "CLEAN",
)

@Entity(
    tableName = "item_journal_entries",
    indices = [
        Index(value = ["sourceType"]),
        Index(value = ["updatedAtEpochMillis"]),
        Index(value = ["sourceType", "syncState"]),
    ],
)
data class ItemJournalEntryEntity(
    @PrimaryKey val itemId: String,
    val sourceType: String,
    val libraryId: String,
    val itemTitle: String,
    val coverUrl: String?,
    val itemKind: String,
    val format: String,
    val rating: Int?,
    val reviewText: String,
    val reviewedAtEpochMillis: Long?,
    val updatedAtEpochMillis: Long,
    val remoteEntryId: String? = null,
    val remoteReviewNoteId: String? = null,
    val remoteUpdatedAtEpochMillis: Long? = null,
    @ColumnInfo(defaultValue = "'CLEAN'") val syncState: String = "CLEAN",
)
