package com.example.unifiedreader.core.model

/** Source-specific container fields; grouping and membership are shared. */
class SeriesGrouping internal constructor(
    internal val containerIdPrefix: String,
    internal val coverUrl: (ReadableItem) -> String?,
    internal val usesRemoteFileId: Boolean,
    internal val includesLocations: Boolean,
)

internal val KavitaSeriesGrouping = SeriesGrouping(
    containerIdPrefix = "${SourceType.KAVITA.name.lowercase()}:series:",
    coverUrl = { item -> item.kavitaSeriesCoverUrl() ?: item.coverUrl },
    usesRemoteFileId = false,
    includesLocations = true,
)

internal val StumpSeriesGrouping = SeriesGrouping(
    containerIdPrefix = "${SourceType.STUMP.name.lowercase()}:series:",
    coverUrl = { item -> item.seriesCoverUrl?.takeIf(String::isNotBlank) },
    usesRemoteFileId = true,
    includesLocations = false,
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
    } ?: firstIssue.title
    val issueCount = issues.size
    return ReadableItem(
        id = seriesContainerId(sourceType, seriesKey),
        sourceType = sourceType,
        libraryId = firstIssue.libraryId,
        remoteId = seriesKey,
        remoteFileId = firstIssue.remoteFileType.takeIf { grouping.usesRemoteFileId },
        title = seriesTitle,
        format = firstIssue.format,
        kind = ReadableItemKind.COMIC,
        coverUrl = grouping.coverUrl(firstIssue),
        description = issues.firstNotNullOfOrNull { issue ->
            issue.description?.takeIf(String::isNotBlank)
        },
        addedAtEpochMillis = issues.mapNotNull(ReadableItem::addedAtEpochMillis).maxOrNull(),
        // A series came out when its first issue did.
        publishedYear = issues.mapNotNull(ReadableItem::publishedYear).minOrNull(),
        issueCount = issueCount,
        comicMetadata = ComicMetadata(
            series = seriesTitle,
            issueTitle = if (issueCount == 1) "1 issue" else "$issueCount issues",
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
