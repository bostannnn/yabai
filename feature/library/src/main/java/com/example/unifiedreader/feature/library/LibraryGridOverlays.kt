package com.example.unifiedreader.feature.library

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.LazyGridLayoutInfo
import androidx.compose.foundation.lazy.grid.LazyGridPrefetchScope
import androidx.compose.foundation.lazy.grid.LazyGridPrefetchStrategy
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.foundation.lazy.layout.NestedPrefetchScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.derivedStateOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryAlphabetSection
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.launch

/** The list's letters: where each section starts, and which one is on top. */
internal class LibraryAlphabet(
    val letters: List<String>,
    val starts: Map<String, Int>,
    /** The letter of the root at an index, the last one at or before it. */
    val letterAt: (rootIndex: Int) -> String?,
)

/** The letters of a list in memory, or the ones the database counted for a paged one ([paged] is not null then). */
@Composable
internal fun rememberLibraryAlphabet(
    sections: List<String?>,
    paged: List<LibraryAlphabetSection>?,
    reversed: Boolean,
): LibraryAlphabet = remember(sections, paged, reversed) {
    if (paged != null) {
        LibraryAlphabet(
            letters = paged.map(LibraryAlphabetSection::letter),
            starts = paged.associate { section -> section.letter to section.itemOffset },
            letterAt = { root -> paged.lastOrNull { section -> section.itemOffset <= root }?.letter },
        )
    } else {
        LibraryAlphabet(
            letters = alphabetNavigationSections(sections.filterNotNull()).let { if (reversed) it.reversed() else it },
            starts = alphabetSectionStarts(sections),
            letterAt = { root -> activeAlphabetSection(sections, firstVisibleItemIndex = root, leadingContentItemCount = 0) },
        )
    }
}

/** The dock includes navigation. Without a dock the viewport may already have taken some or all of it. */
@Composable
internal fun libraryGridBottomInset(): Dp {
    val system = WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
    return libraryGridBottomInset(system, LocalLibraryEdges.current.calculateBottomPadding(), LocalLibraryDockInset.current)
}

fun libraryGridBottomInset(system: Dp, viewport: Dp, dock: Dp): Dp = maxOf(dock, system - viewport)

internal fun libraryAlphabetBottomPadding(bottomInset: Dp): Dp = AppLayout.headingGap + bottomInset

/** What lies over the list: its letters at the edge, and the button back to the top. */
@Composable
internal fun BoxScope.LibraryGridOverlays(
    grid: LazyGridState,
    alphabet: LibraryAlphabet,
    alphabetVisible: Boolean,
    railBesideGrid: Boolean,
    showBackToTop: Boolean,
    leadingContentItemCount: Int,
    // Where the letters start, and how much of it is a heading that stays above the covers.
    top: Dp,
    headingHeight: Int,
    gutter: Dp,
    // What floats over the end of the list below the button.
    foot: Dp,
    bottomInset: Dp,
    onBackToTop: suspend () -> Unit,
) {
    val scope = rememberCoroutineScope()
    val spread = LocalLibrarySpread.current
    // The rail names places in All titles, so it waits until that row reaches the top instead of running
    // over the reading card. It fades with the sort too, keeping its letters while it does.
    val titlesRow = leadingContentItemCount - 1
    val slack = with(LocalDensity.current) { (AppLayout.gridGap * 2).roundToPx() }
    val titlesAtTop by remember(grid, titlesRow, slack) {
        derivedStateOf {
            grid.firstVisibleItemIndex >= titlesRow ||
                grid.layoutInfo.visibleItemsInfo.any { it.index == titlesRow && it.offset.y <= slack }
        }
    }
    val active by remember(grid, alphabet, leadingContentItemCount, headingHeight) {
        derivedStateOf {
            // A cover under the heading is not the first one anybody sees.
            val first = if (headingHeight == 0) null else {
                grid.layoutInfo.visibleItemsInfo.firstOrNull { it.index > titlesRow && it.offset.y + it.size.height > headingHeight }
            }
            alphabet.letterAt((first?.index ?: grid.firstVisibleItemIndex) - leadingContentItemCount)
        }
    }
    val shown = remember { mutableStateOf(alphabet) }
    if (alphabetVisible) shown.value = alphabet
    AnimatedVisibility(
        visible = alphabetVisible && titlesAtTop,
        enter = fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = Modifier.align(Alignment.CenterEnd),
    ) {
        AlphabetNavigationRail(
            sections = shown.value.letters,
            activeSection = active,
            onSectionSelected = { section ->
                alphabet.starts[section]?.let { item ->
                    // Covers on their way to the first rows have no place among other books.
                    spread?.stop()
                    scope.launch { grid.scrollToItem(leadingContentItemCount + item, -headingHeight) }
                }
            },
            modifier = Modifier.padding(top = top, bottom = libraryAlphabetBottomPadding(bottomInset)),
        )
    }
    AnimatedVisibility(
        visible = showBackToTop,
        enter = fadeIn(AppMotion.effects()) + scaleIn(AppMotion.spatial(), initialScale = AppMotion.pressedScale),
        exit = fadeOut(AppMotion.effects()) + scaleOut(AppMotion.spatial(), targetScale = AppMotion.pressedScale),
        modifier = Modifier
            .align(Alignment.BottomEnd)
            .padding(
                end = if (railBesideGrid) BesideRail else gutter,
                bottom = AppLayout.contentBottom + bottomInset + foot,
            ),
    ) {
        LibraryBackToTopButton(onClick = { spread?.stop().also { scope.launch { onBackToTop() } } })
    }
}

/** The grid prepares no rows ahead by itself. The library fetches the covers of the next ones. */
@OptIn(ExperimentalFoundationApi::class)
internal object LibraryGridScrollPrefetchStrategy : LazyGridPrefetchStrategy {
    override fun LazyGridPrefetchScope.onScroll(
        delta: Float,
        layoutInfo: LazyGridLayoutInfo,
    ) = Unit

    override fun LazyGridPrefetchScope.onVisibleItemsUpdated(
        layoutInfo: LazyGridLayoutInfo,
    ) = Unit

    override fun NestedPrefetchScope.onNestedPrefetch(
        firstVisibleItemIndex: Int,
    ) = Unit
}

private val BesideRail = libraryGridNavigationEndPaddingDp + 12.dp
