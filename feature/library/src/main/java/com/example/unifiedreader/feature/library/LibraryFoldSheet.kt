package com.example.unifiedreader.feature.library

import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.AppLayout

/** The list as it lies over one page: what its heading, its end and its letters have to know. */
@Stable
internal class LibraryFoldSheet(
    /** The heading stays at the top. Not with large text or in a low window: there it would take the covers' room. */
    val sticky: Boolean,
    /** How high the room below a short list has to be; null for a list that needs none. */
    val room: (() -> Int)?,
    val touch: LibraryPileTouch,
    val cover: LibrarySheetCover,
    private val density: Density,
) {
    var heading by mutableIntStateOf(0)

    /** So much at the top of the list is not covers. */
    fun pinned(): Int = if (sticky) heading else 0

    fun lettersTop(): Dp = LibraryFoldBar + if (sticky) with(density) { heading.toDp() } else AppLayout.contentTop
}

/** The list of [page], which ends with item [last], in a library [height] high. */
@Composable
internal fun rememberLibraryFoldSheet(
    page: LibraryFoldPage,
    grid: LazyGridState,
    contextKey: String,
    last: Int,
    height: Dp,
    sticky: Boolean,
): LibraryFoldSheet {
    val density = LocalDensity.current
    val touch = remember { LibraryPileTouch() }
    val room = with(density) {
        val view = (height - LibraryFoldBar).roundToPx()
        rememberLibraryFoldRoom(grid, contextKey, last, view, AppLayout.gridGap.roundToPx())
    }
    val stays = sticky && !page.metrics.startsUp && density.fontScale <= LargeFoldText
    return remember(stays, room, density, page.sheet.cover) { LibraryFoldSheet(stays, room, touch, page.sheet.cover, density) }
}
