package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.semantics.semantics
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt

// What the app's bar knows of the library under it, and what takes the bar's place on a list that covers it.

/**
 * The library on screen, once it is there: with books behind its list ([tools]) or without. A phone's list alone covers
 * the bar's place and has the bar's things itself ([holdsBar]).
 */
internal class LibraryHome(val tools: LibraryFoldTools?, val onColour: Boolean, val holdsBar: Boolean)

/** Tells the app's bar what lies under it: the books behind the list, or [onColour] only the colour of one. */
@Composable
internal fun BindLibraryHome(page: LibraryFoldPage?, onColour: Boolean, holdsBar: Boolean, command: LibraryPileCommand?) {
    val header = LocalHeader.current ?: return
    val fold = page?.fold
    val current by rememberUpdatedState(command)
    val tools = remember(fold) { fold?.let { LibraryFoldTools(it) { current } } }
    LendWhileShown(
        header::home,
        remember(tools, onColour, holdsBar) { LibraryHome(tools, onColour = onColour || tools != null, holdsBar) },
    )
}

/** Whether a library has come up under the app's bar. Before that the bar can't know what it will stand on. */
@Composable
fun libraryHomeIsThere(): Boolean = LocalHeader.current?.let { it.home != null } ?: true

/** Whether the colour of the book in front lies under the status bar: the clock on it is white. */
@Composable
fun libraryStandsOnColour(): Boolean = LocalHeader.current?.home?.onColour == true

/** Whether the list has the bar's things on its own sheet, which lies where the bar was. */
@Composable
fun libraryListHoldsBar(): Boolean = LocalHeader.current?.home?.holdsBar == true

/** What takes the top of the sheet while its list holds the bar: how many books are picked. */
@Composable
fun LibraryBarOnSheet(modifier: Modifier = Modifier, content: @Composable RowScope.() -> Unit) {
    val shape = RoundedCornerShape(topStart = LibraryListRadius, topEnd = LibraryListRadius)
    Row(
        modifier.padding(top = librarySheetTop()).fillMaxWidth().background(LocalLoopColors.current.background, shape)
            .heightIn(min = LibraryFoldBar).padding(horizontal = AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

/** The bar's name and tools, on a list that covers the bar. They grow as the sheet rises, so the heading below keeps its place. */
@Composable
internal fun LibraryCoveringBar(sheet: LibraryListSheet, modifier: Modifier = Modifier) {
    val cover = sheet.cover
    val tools = LocalHeader.current?.tools ?: return
    if (cover.isAway && !cover.covers) return
    val share = { if (cover.preview && cover.covers) 1f else cover.share }
    LibrarySheetRow(
        tools,
        modifier.clipToBounds().layout { measurable, constraints ->
            val row = measurable.measure(constraints)
            sheet.row = row.height
            layout(row.width, (row.height * share()).roundToInt()) { row.place(0, 0) }
        }.graphicsLayer { alpha = share() },
        name = tools.name,
    )
}
