package com.example.unifiedreader.feature.library

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.primaryAuthor
import com.example.unifiedreader.ui.theme.AppCoverSwatches

/**
 * What a book without a cover image shows instead: EPUB and PDF get a title cover (colored from
 * the title, title and author set like a book jacket); CBZ and CBR get a series cover (one color
 * per series, issue or volume number large). A comic without a series and number falls back to the
 * title cover.
 */
internal enum class LibraryCoverPlaceholderStyle {
    TitleCover,
    SeriesNumber,
}

internal data class LibraryCoverPlaceholderPalette(
    val container: Color,
    val content: Color,
)

internal data class LibraryCoverPlaceholderSpec(
    val style: LibraryCoverPlaceholderStyle,
    /** The title on a title cover, the series name on a series cover. */
    val heading: String,
    /** The author on a title cover, the issue title on a series cover. */
    val byline: String?,
    /** The issue or volume number on a series cover, e.g. "#52" or "4". */
    val number: String?,
    /** "Vol." when [number] is a volume number. */
    val numberPrefix: String?,
    val formatLabel: String,
    val palette: LibraryCoverPlaceholderPalette,
)

fun generatedJacketSwatches(item: ReadableItem): AppCoverSwatches {
    val ink = libraryCoverPlaceholderSpec(item).palette.container.toArgb()
    return AppCoverSwatches(ink, ink, null)
}

internal fun libraryCoverPlaceholderSpec(
    item: ReadableItem,
): LibraryCoverPlaceholderSpec {
    val formatLabel = item.format.name
    val comic = item.comicMetadata
    val series = comic?.series?.coverDisplayText()
    val issueNumber = issueNumberLabel(comic?.issueNumber)
    val volumeNumber = volumeNumberLabel(comic?.volume)
    val isComicArchive = item.format.isComicReaderFormat()
    val number = issueNumber ?: volumeNumber
    if (isComicArchive && series != null && number != null) {
        return LibraryCoverPlaceholderSpec(
            style = LibraryCoverPlaceholderStyle.SeriesNumber,
            heading = series,
            byline = comic?.issueTitle?.coverDisplayText()?.takeUnless { it.equals(series, ignoreCase = true) },
            number = number,
            numberPrefix = if (issueNumber == null) "Vol." else null,
            formatLabel = formatLabel,
            palette = placeholderPalette(series),
        )
    }
    val title = item.title.coverDisplayText() ?: formatLabel
    return LibraryCoverPlaceholderSpec(
        style = LibraryCoverPlaceholderStyle.TitleCover,
        heading = title,
        byline = (item.bookMetadata?.primaryAuthor() ?: comic?.writers?.firstOrNull())?.coverDisplayText(),
        number = null,
        numberPrefix = null,
        formatLabel = formatLabel,
        palette = placeholderPalette(title),
    )
}

/** Filenames often use underscores for spaces; on a cover they read better as spaces. */
private fun String.coverDisplayText(): String? =
    replace('_', ' ').replace(Whitespace, " ").trim().takeIf(String::isNotEmpty)

private fun issueNumberLabel(
    raw: String?,
): String? = raw?.trim()?.removePrefix("#")?.trim()?.takeIf(String::isNotEmpty)?.let { "#$it" }

private fun volumeNumberLabel(
    raw: String?,
): String? = raw?.trim()?.replace(VolumePrefix, "")?.trim()?.takeIf(String::isNotEmpty)

private fun placeholderPalette(
    key: String,
): LibraryCoverPlaceholderPalette =
    PlaceholderPalettes[Math.floorMod(key.trim().lowercase().hashCode(), PlaceholderPalettes.size)]

/** Muted, dark-enough fills with light text, so they read on light and dark themes alike. */
private val PlaceholderPalettes = listOf(
    LibraryCoverPlaceholderPalette(Color(0xFF0F6E56), Color(0xFFE1F5EE)),
    LibraryCoverPlaceholderPalette(Color(0xFF993C1D), Color(0xFFFAECE7)),
    LibraryCoverPlaceholderPalette(Color(0xFF534AB7), Color(0xFFEEEDFE)),
    LibraryCoverPlaceholderPalette(Color(0xFF185FA5), Color(0xFFE6F1FB)),
    LibraryCoverPlaceholderPalette(Color(0xFF993556), Color(0xFFFBEAF0)),
    LibraryCoverPlaceholderPalette(Color(0xFF854F0B), Color(0xFFFAEEDA)),
    LibraryCoverPlaceholderPalette(Color(0xFF3B6D11), Color(0xFFEAF3DE)),
    LibraryCoverPlaceholderPalette(Color(0xFF5F5E5A), Color(0xFFF1EFE8)),
    LibraryCoverPlaceholderPalette(Color(0xFF0C447C), Color(0xFFE6F1FB)),
    LibraryCoverPlaceholderPalette(Color(0xFF3C3489), Color(0xFFEEEDFE)),
    LibraryCoverPlaceholderPalette(Color(0xFF72243E), Color(0xFFFBEAF0)),
    LibraryCoverPlaceholderPalette(Color(0xFF085041), Color(0xFFE1F5EE)),
)

private val Whitespace = Regex("\\s+")
private val VolumePrefix = Regex("^(vol(ume)?\\.?|v)\\s*(?=\\d)", RegexOption.IGNORE_CASE)
