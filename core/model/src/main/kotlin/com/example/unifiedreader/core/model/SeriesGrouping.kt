package com.example.unifiedreader.core.model

/** Source-specific container fields; grouping and membership are shared. */
class SeriesGrouping internal constructor(
    internal val containerIdPrefix: String,
    internal val coverUrl: (ReadableItem) -> String?,
    private val fields: SeriesContainerFields,
    internal val keyOf: (ReadableItem) -> String?,
    val issueOrder: Comparator<ReadableItem>? = null,
    val globalSeriesIds: Boolean = false,
) {
    internal val usesRemoteFileId get() = fields.usesRemoteFileId
    internal val includesLocations get() = fields.includesLocations
    internal val includesWriters get() = fields.includesWriters
}

internal class SeriesContainerFields(
    val usesRemoteFileId: Boolean,
    val includesLocations: Boolean,
    val includesWriters: Boolean = false,
)

internal val KavitaSeriesGrouping = SeriesGrouping(
    containerIdPrefix = "${SourceType.KAVITA.name.lowercase()}:series:",
    coverUrl = { item -> item.kavitaSeriesCoverUrl() ?: item.coverUrl },
    fields = SeriesContainerFields(usesRemoteFileId = false, includesLocations = true),
    keyOf = { item ->
        val key = item.remoteFileType?.takeIf(String::isNotBlank)
            ?: item.comicMetadata?.series?.takeIf(String::isNotBlank)
            ?: item.title.takeIf(String::isNotBlank)
        key?.takeIf { item.kind == ReadableItemKind.COMIC }?.let { "${item.libraryId}::$it" }
    },
)

fun buildSeriesContainer(
    sourceType: SourceType,
    seriesKey: String,
    issues: List<ReadableItem>,
): ReadableItem {
    val grouping = requireNotNull(sourceType.profile.seriesGrouping)
    val firstIssue = issues.first()
    val aggregatedMetadata = issues.aggregateFacetMetadata()
    val seriesTitle = issues.firstNotNullOfOrNull { issue ->
        issue.comicMetadata?.series?.takeIf(String::isNotBlank)
    } ?: firstIssue.bookMetadata?.seriesName?.takeIf { firstIssue.kind == ReadableItemKind.BOOK } ?: firstIssue.title
    val issueCount = issues.size
    return ReadableItem(
        id = seriesContainerId(sourceType, seriesKey),
        sourceType = sourceType,
        libraryId = firstIssue.libraryId,
        seriesFacets = if (grouping.globalSeriesIds) SeriesFacets(
            issues.map(ReadableItem::libraryId).distinct(), issues.map(ReadableItem::format).distinct(),
        ) else null,
        remoteId = seriesKey,
        remoteFileId = firstIssue.remoteFileType.takeIf { grouping.usesRemoteFileId },
        title = seriesTitle,
        format = firstIssue.format,
        kind = firstIssue.kind,
        coverUrl = grouping.coverUrl(firstIssue),
        description = issues.firstNotNullOfOrNull { issue ->
            issue.description?.takeIf(String::isNotBlank)
        },
        addedAtEpochMillis = issues.mapNotNull(ReadableItem::addedAtEpochMillis).maxOrNull(),
        // A series came out when its first issue did.
        publishedYear = issues.mapNotNull(ReadableItem::publishedYear).minOrNull(),
        issueCount = issueCount,
        bookMetadata = if (firstIssue.kind == ReadableItemKind.BOOK) BookMetadata(
            author = aggregatedMetadata.authors.firstOrNull(), authors = aggregatedMetadata.authors, seriesName = seriesTitle,
        ) else null,
        comicMetadata = ComicMetadata(
            series = seriesTitle,
            issueTitle = if (firstIssue.kind == ReadableItemKind.BOOK) bookCountLabel(issueCount)
                else comicCountLabel(issueCount, volumes = issues.any { it.comicMetadata?.volumeNumber() != null }),
            writers = if (grouping.includesWriters) aggregatedMetadata.writers else emptyList(),
            publishers = aggregatedMetadata.publishers,
            genres = aggregatedMetadata.genres,
            tags = aggregatedMetadata.tags,
            languages = aggregatedMetadata.languages,
            locations = if (grouping.includesLocations) aggregatedMetadata.locations else emptyList(),
        ),
    )
}

private fun ReadableItem.kavitaSeriesCoverUrl(): String? {
    val seriesId = remoteFileType?.takeIf(String::isNotBlank) ?: return null
    val existingCoverUrl = coverUrl?.takeIf(String::isNotBlank) ?: return null
    val baseUrl = existingCoverUrl.substringBefore("/api/Image/", missingDelimiterValue = "")
        .takeIf(String::isNotBlank)
        ?: return null
    val apiKey = existingCoverUrl.substringAfter("apiKey=", missingDelimiterValue = "")
        .substringBefore('&')
        .takeIf(String::isNotBlank)
    return buildString {
        append(baseUrl.trimEnd('/'))
        append("/api/Image/series-cover?seriesId=")
        append(seriesId)
        apiKey?.let { key ->
            append("&apiKey=")
            append(key)
        }
    }
}
