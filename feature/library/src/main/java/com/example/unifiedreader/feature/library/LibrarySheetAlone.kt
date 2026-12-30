package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LocalAppScreenVisibility
import com.example.unifiedreader.ui.components.appSheetPaper
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * One page of the library: the sheet of a series, a list beside or over the books, or a library [without] any. A list
 * [onSlide] has its sheet already, and only lends the page's colour here.
 */
@Composable
internal fun LibraryListPage(
    series: LibrarySeriesPage?,
    without: Boolean,
    onSlide: Boolean,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    content: @Composable BoxScope.() -> Unit,
) {
    when {
        series != null -> LibrarySeriesSheet(series, onSlide, coverImageUrlProvider, content)
        onSlide -> {
            if (without) LendNothingInFront()
            Box(Modifier.fillMaxSize(), content = content)
        }
        else -> Box(Modifier.fillMaxSize().libraryPushedPage(without), content = content)
    }
}

@Composable
private fun LibrarySeriesSheet(
    series: LibrarySeriesPage,
    onSlide: Boolean,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    content: @Composable BoxScope.() -> Unit,
) {
    // The colour is that of the issue to read. While it isn't known the last one stays.
    val pile = rememberAppCoverPileState(count = 1)
    val tones = mapOf(0 to series.read?.item?.let { pileTones(it, coverImageUrlProvider) })
    // Only while it is open: the other screens keep the colour of the book in front of the Library.
    LendLibraryGround(pile, tones, stays = false)
    if (onSlide) return Box(Modifier.fillMaxSize(), content = content)
    val onBackLayer = LocalAppBackLayer.current != null
    val sheet = rememberSheetAlone(librarySheetTop())
    Box(Modifier.fillMaxSize()) {
        if (!onBackLayer) {
            LibraryGround(pile, tones.known(), Modifier.libraryPushedGround(sheet::at)) {
                Size(size.width, sheet.at(this).y + LibraryListRadius.toPx())
            }
        }
        Box(Modifier.fillMaxSize().librarySheetAlone(sheet), content = content)
    }
}

/** Where the sheet's top lies while no books do: at the status bar, or on a phone a little below it, on their colour. */
@Composable
internal fun librarySheetTop(): Dp = if (LocalAppBackLayer.current == null) SheetTop else 0.dp

/** The sheet of a page that has no books beside it. It comes from where the last page's lay, and goes where the next one's lies. */
@Composable
internal fun rememberSheetAlone(top: Dp): LibraryListSheet {
    val header = LocalHeader.current
    val leaves = LocalAppScreenLeaving.current && LocalAppScreenVisibility.current != null
    val cover = rememberLibrarySheetCover(covers = true, waits = false, phone = LocalAppBackLayer.current == null)
    val sheet = remember(cover, top) { LibraryListSheet(cover, top, header?.listSheet?.atBooks) }
    // Its value, not the other page's sheet: two pages without books would ask each other for ever.
    val next = if (leaves) header?.listSheet?.atBooks else null
    SideEffect { if (next != null) sheet.atBooks = next }
    LendListSheet(sheet)
    return sheet
}

/** The paper of [sheet] and all that lies on it, from the sheet's top on. */
@Composable
internal fun Modifier.librarySheetAlone(sheet: LibraryListSheet): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    val onBackLayer = LocalAppBackLayer.current != null
    return padding(top = sheet.top).graphicsLayer {
        val at = sheet.at(this)
        translationX = toEnd * at.x
        translationY = at.y - sheet.top.toPx()
    }.libraryPushedList { if (onBackLayer) appSheetPaper() else phoneSheetPaper() }
}

@Composable
private fun Modifier.phoneSheetPaper(): Modifier {
    val colors = LocalLoopColors.current
    return clip(PhoneSheet).drawWithContent {
        drawRect(colors.background)
        drawContent()
        val line = 1.dp.toPx()
        val corner = CornerRadius(LibraryListRadius.toPx())
        // Its sides and its foot lie outside the window.
        drawRoundRect(
            colors.hair, Offset(-line, line / 2), Size(size.width + 2 * line, size.height + 2 * corner.y), corner, style = Stroke(line),
        )
    }
}

private val SheetTop = 12.dp
private val PhoneSheet = RoundedCornerShape(topStart = LibraryListRadius, topEnd = LibraryListRadius)
