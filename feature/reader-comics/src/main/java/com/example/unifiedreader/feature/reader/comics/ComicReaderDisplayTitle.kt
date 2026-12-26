package com.example.unifiedreader.feature.reader.comics

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.comicVolumeLabel
import com.example.unifiedreader.core.model.comicVolumeNumber
import com.example.unifiedreader.core.model.isGeneratedComicVolumeTitle
import com.example.unifiedreader.core.model.ownIssueTitle
import com.example.unifiedreader.core.model.volumeNumber

/** The second line adds detail when the issue name leaves something out. */
internal data class ComicReaderTitles(
    val title: String,
    val subtitle: String?,
)

/** Omit generated Kavita titles and impossible issue numbers. */
internal fun comicReaderTitles(item: ReadableItem): ComicReaderTitles {
    val metadata = item.comicMetadata
    val series = metadata?.series?.trim()?.takeIf(String::isNotEmpty)
    val issueNumber = metadata?.issueNumber?.trim()
        ?.takeIf { number -> number.isNotEmpty() && !number.startsWith("-") && comicVolumeNumber(number) == null }
    val volume = metadata?.volume?.trim()?.takeIf(String::isNotEmpty)?.let(::formatComicVolumeLabel)
        ?: metadata?.volumeNumber()?.let(::comicVolumeLabel)
    val ownTitle = metadata?.ownIssueTitle()
    val writers = metadata?.writers.orEmpty().map(String::trim).filter(String::isNotEmpty)
        .take(2).joinToString(", ").ifEmpty { null }
    val fileTitle = item.title.trim()
        .takeIf(String::isNotEmpty)
        ?.takeUnless(::isGeneratedComicVolumeTitle)
        ?.takeUnless { title -> GeneratedChapterTitle.matches(title) }
    val title = when {
        series != null && issueNumber != null -> "$series #$issueNumber"
        series != null -> series
        else -> ownTitle ?: fileTitle ?: item.title
    }
    val subtitle = listOfNotNull(
        ownTitle,
        volume,
        writers,
        fileTitle,
    ).firstOrNull { line -> !line.equals(title, ignoreCase = true) }
    return ComicReaderTitles(title = title, subtitle = subtitle)
}

private fun formatComicVolumeLabel(
    volume: String,
): String = when {
    volume.startsWith("vol", ignoreCase = true) -> volume
    // Western comics' ComicInfo keeps the series' first year in Volume: it reads as the year.
    ComicSeriesYear.matches(volume) -> volume
    else -> "Volume $volume"
}

private val ComicSeriesYear = Regex("""^(19|20)\d{2}$""")

// Kavita's placeholder for a chapter without a title, with an impossible number ("Chapter -100000").
private val GeneratedChapterTitle = Regex("""(?i)^chapter\s+-\d+(\.\d+)?$""")
