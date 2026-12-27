package com.example.unifiedreader

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.boundsInWindow
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchField
import com.example.unifiedreader.feature.library.LibraryBrowseTopBarSearchFieldTag
import com.example.unifiedreader.feature.library.LibraryFoldCommand
import com.example.unifiedreader.feature.library.LibraryFoldToolbar
import com.example.unifiedreader.feature.library.LibraryFoldTools
import com.example.unifiedreader.feature.library.LocalLibraryDockInset
import com.example.unifiedreader.feature.library.libraryFoldName
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The library's bar while the books you are reading lie under it: white on their colour, without a surface of its own.
 * It holds the library's name and tools, the search under way, or how many books are picked.
 */
@Composable
internal fun LibraryFoldTopBar(
    fold: LibraryFoldTools,
    selecting: Boolean,
    searching: Boolean,
    selectionBar: @Composable () -> Unit,
    searchField: @Composable RowScope.() -> Unit,
    name: @Composable RowScope.() -> Unit,
    searchButton: @Composable () -> Unit,
    actions: @Composable () -> Unit,
) {
    // The dock has Search. Beside the rail, and wherever the dock makes way, the bar has it.
    val withoutDock = LocalLibraryDockInset.current == 0.dp
    BarFade(selecting) { picking ->
        LibraryFoldToolbar {
            if (picking) {
                selectionBar()
            } else {
                BarFade(searching, Modifier.weight(1f)) { shown ->
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        if (shown) {
                            searchField()
                        } else {
                            Row(Modifier.weight(1f).libraryFoldName(fold), verticalAlignment = Alignment.CenterVertically, content = name)
                            LibraryFoldCommand(fold, searchToo = withoutDock, search = searchButton)
                        }
                    }
                }
                actions()
            }
        }
    }
}

@Composable
private fun BarFade(target: Boolean, modifier: Modifier = Modifier, content: @Composable (Boolean) -> Unit) {
    AnimatedContent(
        targetState = target,
        modifier = modifier,
        transitionSpec = { fadeIn(AppMotion.effects()) togetherWith fadeOut(AppMotion.effects()) },
        contentAlignment = Alignment.Center,
        label = "libraryFoldTopBar",
    ) { shown -> content(shown) }
}

/** The bar over the books ([fold]) fades when the list covers them, and the bar for [picked] books comes on the list's sheet. */
@Composable
internal fun LibraryBarSwap(
    fold: LibraryFoldTools?,
    picked: Boolean,
    pickedBar: @Composable () -> Unit,
    booksBar: @Composable (LibraryFoldTools) -> Unit,
) {
    val last = remember { arrayOfNulls<LibraryFoldTools>(1) }
    if (fold != null) last[0] = fold
    AnimatedVisibility(fold != null, enter = fadeIn(AppMotion.effects()), exit = fadeOut(AppMotion.effects())) {
        last[0]?.let { booksBar(it) }
    }
    AnimatedVisibility(picked, enter = fadeIn(AppMotion.effects()), exit = fadeOut(AppMotion.effects())) { pickedBar() }
}

@Composable
internal fun LibraryPileBar(
    fold: LibraryFoldTools,
    selecting: Boolean,
    source: SourceType,
    connectivity: SourceConnectivityState,
    searchQuery: String,
    onRetry: () -> Unit,
    onOpenSources: (() -> Unit)?,
    onSearchQueryChanged: (String) -> Unit,
    onSearch: () -> Unit,
    onSearchBounds: (Rect) -> Unit,
    selectionBar: @Composable () -> Unit,
    actions: @Composable () -> Unit,
) {
    val ink = LocalLoopColors.current.coverInk
    val place = Modifier.onGloballyPositioned { onSearchBounds(it.boundsInWindow()) }
    LibraryFoldTopBar(
        fold, selecting, searching = searchQuery.isNotBlank(),
        selectionBar = selectionBar,
        searchField = {
            LibraryBrowseTopBarSearchField(
                query = searchQuery, onQueryChanged = onSearchQueryChanged, onClick = onSearch,
                placeholder = "Search",
                modifier = Modifier.weight(1f).then(place),
            )
        },
        name = {
            // The buttons keep their room: the status loses its word first, then the name shortens.
            ReadingSource(source, ink, visibleNameAction(fold.isUp, onOpenSources))
            SourceConnectivityBadge(source, connectivity, visibleNameAction(fold.isUp, onRetry), ink)
        },
        searchButton = {
            LoopIconButton(
                LoopIcons.ToolbarSearch, "Search ${source.displayName()}", onSearch,
                modifier = Modifier.testTag(LibraryBrowseTopBarSearchFieldTag).then(place),
                style = LoopIconStyle.Reading, iconSize = 21.dp, tint = ink,
            )
        },
        actions = actions,
    )
}

internal fun visibleNameAction(folded: Boolean, action: (() -> Unit)?): (() -> Unit)? = action.takeUnless { folded }

@Composable
internal fun ReadingSource(source: SourceType, ink: Color, open: (() -> Unit)?) {
    val button = if (open == null) Modifier else Modifier.clickable(onClick = open).semantics {
        contentDescription = "Choose library source"
    }
    Row(button.padding(vertical = AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically) {
        Text(
            source.displayName(), Modifier.weight(1f, fill = false), color = ink,
            fontWeight = FontWeight.ExtraBold, fontSize = 23.sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        if (open != null) {
            Icon(LoopIcons.Down, null, tint = ink)
        }
    }
}

@Composable
internal fun SearchFieldOnSheet(
    query: String,
    inSeries: Boolean,
    onQueryChanged: (String) -> Unit,
    onClick: () -> Unit,
    onBounds: (Rect) -> Unit,
) {
    LibraryBrowseTopBarSearchField(
        query = query, onQueryChanged = onQueryChanged, onClick = onClick,
        placeholder = if (inSeries) "Title or number" else "Search",
        modifier = Modifier.fillMaxWidth().onGloballyPositioned { onBounds(it.boundsInWindow()) },
    )
}

/** Under the library's name stands what the list shows, and on the list's sheet that is the heading. */
@Composable
internal fun SourceOnSheet(source: SourceType, connectivity: SourceConnectivityState, open: (() -> Unit)?, retry: () -> Unit) {
    val ink = LocalLoopColors.current.muted
    Row(verticalAlignment = Alignment.CenterVertically) {
        ReadingSource(source, ink, open)
        SourceConnectivityBadge(source, connectivity, retry, ink)
    }
}
