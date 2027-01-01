package com.example.unifiedreader.core.model

enum class SourceType {
    KAVITA,
    GRIMMORY,
    BOOKORBIT,
    LOCAL,
}

enum class FormatType {
    CBZ,
    CBR,
    PDF,
    EPUB,
}

enum class ReadableItemKind {
    BOOK,
    COMIC,
}

enum class LocatorType {
    PAGE,
    CFI,
    PERCENT,
}

enum class SyncState {
    CLEAN,
    DIRTY,
    SYNCING,
    FAILED,

    /**
     * Kept on this device only: no upload picks it up and no server refresh replaces it. A journal
     * entry or reading session the reader kept for a book its server no longer has.
     */
    LOCAL_ONLY,
}

/** Unsent work, including failed attempts. A sender may still require DIRTY. */
val SyncState.isPendingUpload: Boolean
    get() = when (this) {
        SyncState.DIRTY, SyncState.FAILED -> true
        SyncState.CLEAN, SyncState.SYNCING, SyncState.LOCAL_ONLY -> false
    }

/** Match stored names exactly. Unknown states must survive Keep and Discard. */
val String.isPendingUploadState: Boolean
    get() = SyncState.entries.any { it.name == this && it.isPendingUpload }

data class Library(
    val id: String,
    val sourceType: SourceType,
    val title: String,
    val remoteId: String? = null,
    val contentType: LibraryContentType = LibraryContentType.UNKNOWN,
)

enum class LibraryContentType {
    BOOKS,
    COMICS,
    UNKNOWN,
}

data class ReadableItem(
    val id: String,
    val sourceType: SourceType,
    val libraryId: String,
    val remoteId: String? = null,
    val isLocalImport: Boolean = false,
    val remoteFileId: String? = null,
    val remoteFileType: String? = null,
    val title: String,
    val format: FormatType,
    val kind: ReadableItemKind = format.defaultReadableItemKind(),
    val pageCount: Int? = null,
    val coverUrl: String? = null,
    val seriesCoverUrl: String? = null,
    val description: String? = null,
    val addedAtEpochMillis: Long? = null,
    /** The year it came out, as its server records it. */
    val publishedYear: Int? = null,
    val issueCount: Int? = null,
    val bookMetadata: BookMetadata? = null,
    val comicMetadata: ComicMetadata? = null,
    val remoteSeries: RemoteSeries? = null,
    val seriesFacets: SeriesFacets? = null,
    /** Only ON_HOLD or DROPPED. All other reading states come from progress. */
    val setAside: LibraryReadingStatus? = null,
)

data class ReadingProgress(
    val itemId: String,
    val locatorType: LocatorType,
    val page: Int? = null,
    val cfi: String? = null,
    val percent: Double? = null,
    val isFinished: Boolean = false,
    val syncState: SyncState = SyncState.CLEAN,
    val updatedAtEpochMillis: Long? = null,
)

fun ReadableItem.libraryPrimaryText(): String = when (kind) {
    ReadableItemKind.BOOK -> title
    ReadableItemKind.COMIC -> comicMetadata?.series?.takeIf(String::isNotBlank) ?: title
}

fun ReadableItem.librarySecondaryText(): String? = when (kind) {
    ReadableItemKind.BOOK -> bookMetadata?.primaryAuthor()?.takeIf(String::isNotBlank)
    ReadableItemKind.COMIC -> {
        val metadata = comicMetadata ?: return null
        // A Kavita volume's generated "Chapter v1" reads "Volume 1".
        val issueTitle = metadata.ownIssueTitle() ?: metadata.volumeNumber()?.let(::comicVolumeLabel) ?: return null
        if (issueTitle == libraryPrimaryText()) null else issueTitle
    }
}

fun ReadableItem.libraryDisplayLabel(): String = when (kind) {
    ReadableItemKind.BOOK -> title
    ReadableItemKind.COMIC -> listOfNotNull(
        libraryPrimaryText().takeIf(String::isNotBlank),
        librarySecondaryText(),
    ).distinct().joinToString(": ").ifBlank { title }
}

private fun FormatType.defaultReadableItemKind(): ReadableItemKind = when (this) {
    FormatType.CBZ,
    FormatType.CBR -> ReadableItemKind.COMIC
    FormatType.EPUB,
    FormatType.PDF -> ReadableItemKind.BOOK
}

fun SourceType.remoteLibraryId(
    remoteId: String,
): String = "${name.lowercase()}:library:$remoteId"

fun SourceType.remoteItemId(
    remoteId: String,
): String = "${name.lowercase()}:item:$remoteId"

/** The server behind an id [remoteItemId] made ("grimmory:item:12" is Grimmory's), or null. */
fun remoteItemSourceType(
    itemId: String,
): SourceType? = SourceType.entries.firstOrNull { sourceType ->
    itemId.startsWith("${sourceType.name.lowercase()}:item:")
}

fun seriesContainerId(
    sourceType: SourceType,
    seriesKey: String,
): String = requireNotNull(sourceType.profile.seriesGrouping).containerIdPrefix + seriesKey

fun ReadableItem.isSeriesContainer(): Boolean =
    sourceType.profile.seriesGrouping?.let { grouping -> id.startsWith(grouping.containerIdPrefix) } == true

fun ReadableItem.supportsManualReadStatusAction(): Boolean =
    sourceType.profile.supportsManualReadStatus && !isSeriesContainer()

fun ReadableItem.seriesGroupKey(): String? =
    if (isSeriesContainer()) null else sourceType.profile.seriesGrouping?.keyOf?.invoke(this)

fun ReadableItem.comicSeriesPreferenceKey(): String? {
    if (kind != ReadableItemKind.COMIC || sourceType.profile.seriesGrouping == null) return null
    val key = if (isSeriesContainer()) remoteId?.takeIf(String::isNotBlank) else seriesGroupKey()
    return key?.let { if (sourceType.profile.seriesGrouping?.globalSeriesIds == true) "$libraryId::$it" else it }
}

fun ReadableItem.belongsToSeries(
    seriesKey: String,
): Boolean = seriesGroupKey() == seriesKey

fun ReadableItem.kavitaCatalogSeriesKey(): String? {
    if (sourceType != SourceType.KAVITA) return null
    if (isSeriesContainer()) return remoteId?.takeIf(String::isNotBlank)
    val seriesId = remoteFileType?.takeIf(String::isNotBlank) ?: return null
    return "$libraryId::$seriesId"
}
