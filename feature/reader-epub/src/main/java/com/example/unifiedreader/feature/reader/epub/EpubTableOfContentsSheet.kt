package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.core.ReaderChromeDefaults
import com.example.unifiedreader.feature.reader.core.LocalReaderCover
import com.example.unifiedreader.feature.reader.core.ReaderPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelFooter
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.core.readerOverlayTokens
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.theme.LoopType
import kotlin.math.roundToInt

/**
 * The book's table of contents as a start-edge panel between the bars (a bottom sheet on
 * phones). Chapter ordinals exclude wrappers and nested headings. The current entry says how far into it
 * you are; entries already read are muted with a check; the list opens two rows above the
 * current entry; the footer is the chapter and the book's progress with a bar.
 */
@Composable
internal fun EpubTableOfContentsSheet(
    entries: List<EpubTocEntry>,
    bookTitle: String,
    currentHref: String?,
    currentProgress: Double,
    isOpen: Boolean,
    slot: ReaderPanelSlot,
    onDismissRequest: () -> Unit,
    onEntrySelected: (EpubTocEntry) -> Unit,
) {
    val tokens = readerOverlayTokens()
    val activeEntry = remember(entries, currentProgress, currentHref) {
        entries.activeEpubTocEntry(
            currentHref = currentHref,
            currentProgress = currentProgress,
        )
    }
    val chapterPosition = remember(entries, activeEntry) {
        entries.epubTocChapterPosition(activeEntry)
    }
    val ordinals = remember(entries) {
        entries.epubTocChapterIndices().mapIndexed { index, row -> row to (index + 1) }.toMap()
    }
    val activeFraction = remember(entries, activeEntry, currentProgress) {
        activeEntry?.let { entry -> entries.epubTocEntryFraction(entry, currentProgress) }
    }
    val listState = rememberLazyListState()
    LaunchedEffect(isOpen, activeEntry?.id, entries) {
        if (!isOpen) return@LaunchedEffect
        val index = entries.indexOfFirst { it.id == activeEntry?.id }
        if (index >= 0) {
            listState.scrollToItem((index - EpubTocRowsAboveActive).coerceAtLeast(0))
        }
    }

    ReaderPanel(
        visible = isOpen,
        placement = AppFloatingPanelPlacement.Start,
        width = ReaderChromeDefaults.contentsWidth,
        slot = slot,
        onDismissRequest = onDismissRequest,
        testTag = EpubTocSheetTag,
    ) {
        val cover = LocalReaderCover.current?.takeIf {
            showContentsBook(slot.sheetMaxHeight, bookTitle, LocalDensity.current.fontScale)
        }
        val position = chapterPosition?.let { "Chapter ${it.index} of ${it.count}" }
        AppPanelHeader(
            title = "Contents",
            prominent = true,
            subtitle = if (cover == null) epubTocSubtitle(bookTitle, ordinals.size) else null,
            onClose = onDismissRequest,
        )
        if (cover != null) {
            AppBookRow(
                title = bookTitle,
                titleStyle = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
                modifier = Modifier.padding(horizontal = AppLayout.inset),
                cover = { cover(Modifier.size(AppBookRowDefaults.coverWidth, AppBookRowDefaults.coverWidth * 1.5f)) },
                supporting = {
                    val label = position ?: epubTocSubtitle("", ordinals.size)
                    if (label.isNotBlank()) AppBookRowLine(label, color = tokens.colors.secondaryText)
                },
            )
        }
        if (entries.isEmpty()) {
            Text(
                text = "No table of contents",
                style = MaterialTheme.typography.bodyMedium,
                color = tokens.colors.secondaryText,
                modifier = Modifier.padding(horizontal = 20.dp, vertical = 16.dp),
            )
        } else {
            // Fills the panel, so the footer stays at its bottom under a short list.
            LazyColumn(
                state = listState,
                modifier = Modifier.weight(1f),
                contentPadding = PaddingValues(start = 10.dp, end = 10.dp, top = 4.dp, bottom = 10.dp),
                verticalArrangement = Arrangement.spacedBy(2.dp),
            ) {
                itemsIndexed(items = entries, key = { _, entry -> entry.id }) { row, entry ->
                    val selected = entry.id == activeEntry?.id
                    EpubTableOfContentsRow(
                        entry = entry,
                        ordinal = ordinals[row],
                        selected = selected,
                        finished = entry.isEpubTocEntryFinished(activeEntry),
                        throughLabel = activeFraction?.takeIf { selected }?.let(::epubTocThroughLabel),
                        onClick = { onEntrySelected(entry) },
                    )
                }
            }
        }
        ReaderPanelFooter(
            position = if (cover != null) "Book progress" else position.orEmpty(),
            percent = buildEpubPercentLabel(currentProgress),
        ) {
            AppProgressBar(
                fraction = currentProgress.toFloat().coerceIn(0f, 1f),
                modifier = Modifier.fillMaxWidth(),
                progressColor = tokens.colors.accent,
                trackColor = tokens.colors.track,
            )
        }
    }
}

// Short phone sheets need room for the chapter list and progress footer.
internal fun showContentsBook(maxHeight: Dp, title: String, fontScale: Float): Boolean =
    title.isNotBlank() && (maxHeight == Dp.Unspecified || maxHeight >= 360.dp * fontScale)

@Composable
private fun EpubTableOfContentsRow(
    entry: EpubTocEntry,
    ordinal: Int?,
    selected: Boolean,
    finished: Boolean,
    throughLabel: String?,
    onClick: () -> Unit,
) {
    val tokens = readerOverlayTokens()
    val titleColor = when {
        selected -> tokens.colors.accent
        finished -> tokens.colors.secondaryText
        else -> tokens.colors.primaryText
    }
    AppDivider()
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .heightIn(min = EpubTocRowHeight)
            .semantics { this.selected = selected }
            .clickable(onClick = onClick)
            .padding(start = 10.dp + tocRowIndent(entry.depth), end = 10.dp, top = 6.dp, bottom = 6.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(10.dp),
    ) {
        Text(
            text = ordinal?.toString()?.padStart(2, '0').orEmpty(),
            style = MaterialTheme.typography.labelMedium.copy(fontFeatureSettings = "tnum"),
            color = if (selected) titleColor else tokens.colors.secondaryText,
            modifier = Modifier.widthIn(min = 32.dp),
        )
        Column(modifier = Modifier.weight(1f)) {
            Text(
                text = entry.title,
                style = LoopType.synopsis.copy(fontSize = 18.sp, lineHeight = 22.sp),
                fontWeight = if (selected) FontWeight.SemiBold else FontWeight.Medium,
                color = titleColor,
                maxLines = 2,
                overflow = TextOverflow.Ellipsis,
            )
            throughLabel?.let { label ->
                Text(
                    text = label,
                    style = MaterialTheme.typography.labelSmall.copy(fontSize = 12.sp),
                    fontWeight = FontWeight.SemiBold,
                    color = titleColor.copy(alpha = 0.8f),
                    maxLines = 1,
                )
            }
        }
        if (selected || finished) EpubTocStatusIcon(selected, titleColor)
        entry.position?.let { position ->
            // A fixed column, so the read checks before it line up.
            Text(
                text = position.toString(),
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 12.sp, fontFeatureSettings = "tnum"),
                color = if (selected) titleColor else tokens.colors.secondaryText,
                maxLines = 1,
                textAlign = TextAlign.End,
                modifier = Modifier.widthIn(min = 32.dp),
            )
        }
    }
}

@Composable
private fun EpubTocStatusIcon(selected: Boolean, tint: Color) {
    Icon(
        imageVector = if (selected) AppIcons.MenuBook else AppIcons.Check,
        contentDescription = if (selected) null else "Read",
        tint = tint,
        modifier = Modifier.size(18.dp),
    )
}

/** "A Short History of Rain · 6 chapters". */
internal fun epubTocSubtitle(bookTitle: String, chapterCount: Int): String = listOfNotNull(
    bookTitle.trim().takeIf(String::isNotEmpty),
    when (chapterCount) {
        0 -> null
        1 -> "1 chapter"
        else -> "$chapterCount chapters"
    },
).joinToString(" · ")

/** "40% through". */
internal fun epubTocThroughLabel(fraction: Float): String = "${(fraction.coerceIn(0f, 1f) * 100f).roundToInt()}% through"

private fun tocRowIndent(depth: Int): Dp = (depth.coerceAtLeast(0) * 22).dp

private val EpubTocRowHeight = 48.dp

/** Rows kept above the current entry when the list opens, so it reads in context. */
private const val EpubTocRowsAboveActive = 2

internal const val EpubTocSheetTag = "epub-toc-sheet"
