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
    val rows = remember(entry.readingDirectionLibraries, entry.readerModeLibraries) {
        buildReadingDefaultsRows(entry.readingDirectionLibraries, entry.readerModeLibraries)
    }
    SettingsPageContainer(contentTopInset = contentTopInset, horizontalPadding = horizontalPadding) {
        SettingsPageLine(if (rows.isEmpty()) "Sync this server to set how each of its libraries opens." else ReadingDefaultsNote)
        rows.forEachIndexed { index, row ->
            if (index > 0) AppDivider(color = LocalLoopColors.current.hair)
            LibraryDefaults(row, onLibraryDirectionSelected, onLibraryModeSelected)
        }
    }
}

@Composable
private fun LibraryDefaults(
    row: ReadingDefaultsRow,
    onLibraryDirectionSelected: (String, ComicReadingDirection) -> Unit,
    onLibraryModeSelected: (String, ComicReaderMode) -> Unit,
) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
        AppSectionHeading(row.title)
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
)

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
