package com.example.unifiedreader.feature.library

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppReadPill
import com.example.unifiedreader.ui.components.AppReadPillDefaults
import com.example.unifiedreader.ui.components.LocalAppScreenVisibility
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.appSystemBars
import com.example.unifiedreader.ui.theme.AppMotion

/** The room at the end of the list that the pill of a series takes, above the dock. */
internal val LibraryReadPillRoom = AppReadPillDefaults.height + AppReadPillDefaults.clearance

/**
 * Reading the next issue of [page], over the dock of a phone. It comes when the page has, and goes down with the dock
 * where that makes way, into its place.
 */
@Composable
internal fun BoxScope.LibraryReadPill(
    page: LibrarySeriesPage,
    shown: Boolean,
    onRead: (ReadableItem) -> Unit,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    modifier: Modifier = Modifier,
) {
    val read = page.read
    val changes = LocalAppScreenVisibility.current != null
    var came by remember { mutableStateOf(false) }
    LaunchedEffect(changes) { if (!changes) came = true }
    val dock = LocalLibraryDockInset.current
    val edge = WindowInsets.appSystemBars.asPaddingValues().calculateBottomPadding()
    val away by animateFloatAsState(
        if (LocalLibraryDockScroll.current?.hidden == true) 1f else 0f, AppMotion.spatialFast(), label = "readPill",
    )
    val rise = with(LocalDensity.current) { AppReadPillDefaults.rise.roundToPx() }
    AnimatedVisibility(
        visible = shown && came && read != null,
        enter = slideInVertically(AppMotion.spatial()) { rise } + fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = modifier.align(Alignment.BottomCenter)
            .graphicsLayer { translationY = away * (dock - edge).coerceAtLeast(0.dp).toPx() }
            .padding(start = appGutter(), end = appGutter(), bottom = dock + AppReadPillDefaults.clearance),
    ) {
        if (read != null) {
            LendListFoot(LibraryReadPillRoom)
            AppReadPill(read.action, onClick = { onRead(read.item) }) { bounds ->
                VisibleResolvedLibraryCover(
                    read.item, coverImageUrlProvider, onCoverVisible, imageVariant = LibraryCoverImageVariant.ShelfRow,
                    showReadBadge = false, modifier = bounds,
                )
            }
        }
    }
}

@Composable
private fun LendListFoot(room: Dp) {
    val header = LocalHeader.current ?: return
    DisposableEffect(header, room) {
        header.listFoot = room
        onDispose { header.listFoot = 0.dp }
    }
}

/** How much of the list's foot, above the dock, something floats over: a message stands above that. */
@Composable
fun libraryListFoot(): Dp = LocalHeader.current?.listFoot ?: 0.dp
