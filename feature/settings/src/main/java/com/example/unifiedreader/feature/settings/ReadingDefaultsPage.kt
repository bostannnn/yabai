package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.reader.preferences.ComicReaderMode
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.feature.settings.direction.ReadingDirectionLibraryUiState
import com.example.unifiedreader.feature.settings.mode.ReaderModeLibraryUiState
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppGroupLabel
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** What the defaults reach: what you set for a book or a series in the reader wins (`ComicReadingDirectionResolver`). */
internal const val ReadingDefaultsNote =
    "Comics in each library open this way, unless you picked something else for a book or a series in the reader."

/** How a server's comics open: direction and layout for each library, set as soon as they are picked. */
@Composable
internal fun ReadingDefaultsPage(
    entry: SourceSettingsEntry,
    onLibraryDirectionSelected: (String, ComicReadingDirection) -> Unit,
    onLibraryModeSelected: (String, ComicReaderMode) -> Unit,
    contentTopInset: Dp,
    horizontalPadding: Dp,
) {
    val sync = entry.connection.librarySync
    val libraries = entry.connection.availableLibraries
    val rows = remember(entry.readingDirectionLibraries, entry.readerModeLibraries, sync, libraries) {
        val defaults = buildReadingDefaultsRows(entry.readingDirectionLibraries, entry.readerModeLibraries)
        if (sync == null || sync.seriesDefaults.isEmpty()) defaults else {
            val byId = defaults.associateBy { it.libraryId }
            libraries.filter { it.id in sync.seriesDefaults && it.id in sync.ids }
                .sortedBy { it.title.lowercase() }
                .map { library ->
                    val row = byId[library.id] ?: ReadingDefaultsRow(library.id, library.title, null, null)
                    row.copy(grouped = sync.showsSeries(library.id), comics = library.id in sync.comicLibraries)
                }
        }
    }
    SettingsPageContainer(contentTopInset = contentTopInset, horizontalPadding = horizontalPadding) {
        if (rows.isEmpty()) SettingsPageLine("Sync this server to set how each of its libraries opens.")
        else if (rows.any { it.direction != null || it.mode != null }) SettingsPageLine(ReadingDefaultsNote)
        rows.forEachIndexed { index, row ->
            if (index > 0) AppDivider(color = LocalLoopColors.current.hair)
            LibraryDefaults(row, onLibraryDirectionSelected, onLibraryModeSelected) { grouped ->
                if (grouped != row.grouped) entry.actions.libraries?.showSeries?.invoke(row.libraryId, grouped)
            }
        }
    }
}

@Composable
private fun LibraryDefaults(
    row: ReadingDefaultsRow,
    onLibraryDirectionSelected: (String, ComicReadingDirection) -> Unit,
    onLibraryModeSelected: (String, ComicReaderMode) -> Unit,
    onGroupingSelected: (Boolean) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        AppSectionHeading(row.title)
        row.grouped?.let { current ->
            DefaultChoice(
                "Show as", listOf(true, false), current, row::groupingLabel,
                { if (it) LoopIcons.PileN else LoopIcons.Book }, onGroupingSelected,
            )
        }
        if (row.direction == null && row.mode == null) return@Column
        val direction: @Composable (Modifier) -> Unit = { modifier ->
            row.direction?.let { current ->
                DefaultChoice(
                    "Direction", ComicReadingDirection.entries, current, { it.wordsLabel },
                    { if (it == ComicReadingDirection.RTL) LoopIcons.Prev else LoopIcons.Next },
                    { onLibraryDirectionSelected(row.libraryId, it) }, modifier,
                )
            }
        }
        val mode: @Composable (Modifier) -> Unit = { modifier ->
            row.mode?.let { current ->
                DefaultChoice(
                    "Open as", ComicReaderMode.entries, current, { it.label },
                    { if (it == ComicReaderMode.Paged) LoopIcons.PageY else LoopIcons.ScrollY },
                    { onLibraryModeSelected(row.libraryId, it) }, modifier,
                )
            }
        }
        BoxWithConstraints {
            // Side by side, "Right to left" has no room on a phone.
            if (resolveSettingsAdaptiveLayout(maxWidth.value.toInt()).useInlineChoiceControls) {
                Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap)) {
                    direction(Modifier.weight(1f))
                    mode(Modifier.weight(1f))
                }
            } else {
                Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                    direction(Modifier)
                    mode(Modifier)
                }
            }
        }
    }
}

@Composable
private fun <T> DefaultChoice(
    label: String,
    options: List<T>,
    selected: T,
    name: (T) -> String,
    icon: (T) -> ImageVector,
    onSelected: (T) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        AppGroupLabel(label)
        AppSegmentedRow(Modifier.fillMaxWidth()) {
            options.forEach { option ->
                AppSegment(
                    selected = option == selected,
                    onClick = { onSelected(option) },
                    label = { Text(name(option)) },
                    icon = { Icon(icon(option), contentDescription = null) },
                )
            }
        }
    }
}

internal data class ReadingDefaultsRow(
    val libraryId: String,
    val title: String,
    val direction: ComicReadingDirection?,
    val mode: ComicReaderMode?,
    val grouped: Boolean? = null,
    val comics: Boolean = false,
)

internal fun ReadingDefaultsRow.groupingLabel(series: Boolean) = when {
    series -> "Series"
    comics -> "Single issues"
    else -> "Single books"
}

/** One row per library, joining the direction and layout lists on the library id. */
internal fun buildReadingDefaultsRows(
    directionLibraries: List<ReadingDirectionLibraryUiState>,
    modeLibraries: List<ReaderModeLibraryUiState>,
): List<ReadingDefaultsRow> {
    val modesById = modeLibraries.associateBy { it.libraryId }
    val rows = directionLibraries.map { library ->
        ReadingDefaultsRow(
            libraryId = library.libraryId,
            title = library.title,
            direction = library.direction,
            mode = modesById[library.libraryId]?.mode,
        )
    }
    val seen = rows.mapTo(mutableSetOf()) { it.libraryId }
    return rows + modeLibraries
        .filterNot { it.libraryId in seen }
        .map { library ->
            ReadingDefaultsRow(
                libraryId = library.libraryId,
                title = library.title,
                direction = null,
                mode = library.mode,
            )
        }
}
