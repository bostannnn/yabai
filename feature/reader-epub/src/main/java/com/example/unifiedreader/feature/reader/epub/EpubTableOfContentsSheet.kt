package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.core.LocalReaderCover
import com.example.unifiedreader.feature.reader.core.ReaderPanel
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import kotlinx.coroutines.flow.first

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
    if (!isOpen) return
    val active = entries.activeEpubTocEntry(currentProgress, currentHref)
    val chapter = entries.epubTocChapterPosition(active)
    val ordinals = remember(entries) {
        entries.epubTocChapterIndices().mapIndexed { index, row -> row to (index + 1) }.toMap()
    }
    val chapterLabel = chapter?.let { "Chapter ${it.index} of ${it.count}" } ?: epubTocSubtitle("", ordinals.size)
    ReaderPanel(
        visible = isOpen,
        placement = AppFloatingPanelPlacement.Start,
        width = Reader.panelWidth,
        expandable = entries.isNotEmpty(),
        slot = slot,
        onDismissRequest = onDismissRequest,
        testTag = EpubTocSheetTag,
    ) {
        AppPanelHeader("Contents", onBack = { dismiss() }, onClose = { dismiss() })
        Column(Modifier.fillMaxWidth().padding(Reader.panelPadding)) {
            val startsAtHalf = currentAppWindowWidth() == AppWindowWidth.Compact &&
                currentAppWindowHeight() != AppWindowHeight.Compact && entries.isNotEmpty()
            val openingHeight = if (startsAtHalf) LocalConfiguration.current.screenHeightDp.dp / 2 else slot.sheetMaxHeight
            if (showContentsBook(openingHeight, bookTitle, LocalDensity.current.fontScale)) {
                EpubTocBook(bookTitle, chapterLabel)
            } else {
                Text(
                    chapterLabel, color = LocalLoopColors.current.muted, fontSize = 14.sp,
                    modifier = Modifier.padding(bottom = Reader.rowPadding),
                )
            }
            EpubTocList(entries, active, ordinals) { entry -> this@ReaderPanel.dismissThen { onEntrySelected(entry) } }
        }
    }
}

@Composable
private fun EpubTocBook(title: String, label: String) {
    val colors = LocalLoopColors.current
    Row(
        Modifier.fillMaxWidth().padding(Reader.bookPadding),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(17.dp),
    ) {
        LocalReaderCover.current?.invoke(Modifier.size(63.dp, 94.5.dp).clip(Reader.coverShape))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
            Text(
                title, color = colors.onBackground, fontFamily = LoopType.reader, fontWeight = FontWeight(560),
                fontSize = 28.sp, lineHeight = 29.4.sp, letterSpacing = (-0.7).sp,
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            Text(label, color = colors.muted, fontWeight = FontWeight(510), fontSize = 14.sp, lineHeight = 20.sp)
        }
    }
}

@Composable
private fun EpubTocList(
    entries: List<EpubTocEntry>,
    active: EpubTocEntry?,
    ordinals: Map<Int, Int>,
    onEntrySelected: (EpubTocEntry) -> Unit,
) {
    if (entries.isEmpty()) {
        Text("No table of contents", color = LocalLoopColors.current.muted)
        return
    }
    val listState = rememberLazyListState()
    LaunchedEffect(active?.id, entries) {
        val index = entries.indexOfFirst { it.id == active?.id }
        if (index >= 0) listState.revealActiveEntry(index)
    }
    LazyColumn(state = listState, modifier = Modifier.fillMaxHeight()) {
        itemsIndexed(entries, key = { _, entry -> entry.id }) { row, entry ->
            EpubTableOfContentsRow(entry, ordinals[row], entry.id == active?.id) { onEntrySelected(entry) }
        }
    }
}

private suspend fun androidx.compose.foundation.lazy.LazyListState.revealActiveEntry(index: Int) {
    androidx.compose.runtime.snapshotFlow { layoutInfo.visibleItemsInfo }.first { it.isNotEmpty() }
    val row = layoutInfo.visibleItemsInfo.find { it.index == index }
    if (row == null || row.offset + row.size > layoutInfo.viewportEndOffset) {
        // The layout snapshot can arrive during measurement. Reveal the row on the next pass.
        requestScrollToItem(index)
    }
}

@Composable
private fun EpubTableOfContentsRow(entry: EpubTocEntry, ordinal: Int?, selected: Boolean, onClick: () -> Unit) {
    val colors = LocalLoopColors.current
    val ink = if (selected) colors.action else colors.onBackground
    Column(
        Modifier.fillMaxWidth().semantics { this.selected = selected }
            .clickable(role = Role.Button, onClick = onClick),
    ) {
        Box(Modifier.fillMaxWidth().height(1.dp).background(colors.hair))
        Row(
            Modifier.fillMaxWidth().heightIn(min = 52.dp)
                .padding(start = Reader.nestedIndent * entry.depth.coerceIn(0, 4))
                .padding(vertical = Reader.rowPadding),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(15.dp),
        ) {
            Text(
                ordinal?.toString()?.padStart(2, '0').orEmpty(), modifier = Modifier.widthIn(min = 38.dp),
                color = if (selected) ink else colors.muted, fontWeight = FontWeight(510), fontSize = 14.sp,
            )
            Text(
                entry.title, modifier = Modifier.weight(1f), fontFamily = LoopType.reader,
                fontSize = 21.sp, lineHeight = 25.2.sp, letterSpacing = (-0.4).sp,
                fontWeight = FontWeight(if (selected) 680 else 500), color = ink,
            )
            if (selected) Icon(LoopIcons.Book, null, tint = ink, modifier = Modifier.size(19.dp))
        }
    }
}

internal fun showContentsBook(maxHeight: Dp, title: String, fontScale: Float): Boolean =
    title.isNotBlank() && (maxHeight == Dp.Unspecified || maxHeight >= 360.dp * fontScale)

internal fun epubTocSubtitle(bookTitle: String, chapterCount: Int): String = listOfNotNull(
    bookTitle.trim().takeIf(String::isNotEmpty),
    when (chapterCount) {
        0 -> null
        1 -> "1 chapter"
        else -> "$chapterCount chapters"
    },
).joinToString(" · ")

internal const val EpubTocSheetTag = "epub-toc-sheet"
