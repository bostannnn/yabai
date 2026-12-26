package com.example.unifiedreader.feature.library

import androidx.compose.foundation.focusable
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEvent
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.onClick
import androidx.compose.ui.semantics.onLongClick
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.min
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.appCoverPileSemantics
import com.example.unifiedreader.ui.components.appCoverPileSwipe

/**
 * The first item of the list: a window as high as the header, through which the books behind it are seen. It takes
 * the touches for them, and is what TalkBack and a keyboard find: one element that goes from book to book.
 */
@Composable
internal fun LibraryPileWindow(page: LibraryFoldPage, touch: LibraryPileTouch, gap: Dp, modifier: Modifier = Modifier) {
    val window = modifier.libraryFoldWindow(page.fold, gap).testTag(LibraryPileTag)
    if (page.books.isEmpty()) {
        val says = if (page.isLoading) "Loading the books you are reading" else "$NothingInProgress. $OpenAnything"
        Spacer(window.semantics { contentDescription = says })
        return
    }
    val openDetails = rememberBookDetails({ touch.jacket }, page::showDetails)
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    SideEffect { touch.focused = focused }
    DisposableEffect(touch) { onDispose { touch.pressed = false } }
    Box(window) {
        Box(
            Modifier.fillMaxSize()
                .appCoverPileSwipe(page.pile, page.metrics.cover.width)
                .pileTaps(page, touch, openDetails)
                .onKeyEvent { event -> page.key(event) }
                .focusable(interactionSource = interaction)
                .appCoverPileSemantics(page.pile) { index -> page.words.getOrNull(index)?.spoken.orEmpty() }
                .semantics {
                    contentDescription = "In progress"
                    onClick(page.words.getOrNull(page.pile.settled)?.action) { page.readFront(); true }
                    onLongClick("Details") { openDetails(); true }
                },
        )
        AppIconButton(
            onClick = openDetails,
            modifier = Modifier.align(Alignment.TopCenter).pileMorePlace(page.metrics).size(MoreTouch)
                .semantics { contentDescription = "Details" },
        ) {}
    }
}

/** The icon is drawn with the words. This is its touch, at the same place in the window. */
private fun Modifier.pileMorePlace(metrics: LibraryFoldMetrics) = layout { measurable, constraints ->
    val button = measurable.measure(constraints.copy(minWidth = 0, minHeight = 0))
    layout(button.width, button.height) {
        val aside = min(metrics.width, WidestWords) / 2 - MoreInset - MoreIcon / 2
        val top = metrics.wordsTop + metrics.titleLine / 2 - LibraryFoldBar
        button.placeRelative(aside.roundToPx(), top.roundToPx() - button.height / 2)
    }
}

/** A tap reads the book in front; on a cover beside it, it brings that one to the front. */
@Composable
private fun Modifier.pileTaps(page: LibraryFoldPage, touch: LibraryPileTouch, openDetails: () -> Unit): Modifier {
    val haptics = LocalHapticFeedback.current
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1 else -1
    val details by rememberUpdatedState(openDetails)
    return pointerInput(page, toEnd) {
        fun booksAside(at: Offset): Int? = page.metrics.booksAside((at.x - size.width / 2).toDp() * toEnd, at.y.toDp() + LibraryFoldBar)
        var start = Offset.Zero
        detectTapGestures(
            onPress = { at ->
                start = at
                touch.pressed = booksAside(at) == 0
                tryAwaitRelease()
                touch.pressed = false
            },
            onLongPress = { at ->
                if (booksAside(at) == 0) {
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    details()
                }
            },
            onTap = { at ->
                // A swipe so quick that nothing came between its start and its end is still not a tap.
                val stayed = (at - start).getDistance() <= viewConfiguration.touchSlop
                when (val aside = booksAside(at).takeIf { stayed }) {
                    null -> Unit
                    0 -> page.readFront()
                    else -> page.pile.turnBy(aside)
                }
            },
        )
    }
}

private fun LibraryFoldPage.key(event: KeyEvent): Boolean {
    val down = event.type == KeyEventType.KeyDown
    val turn = when (event.key) {
        Key.DirectionRight -> 1
        Key.DirectionLeft -> -1
        else -> 0
    }
    val reads = event.key == Key.Enter || event.key == Key.NumPadEnter || event.key == Key.DirectionCenter
    if (turn != 0 && down) pile.turnBy(turn)
    if (reads && !down) readFront()
    return reads || (turn != 0 && books.size > 1)
}

internal const val LibraryPileTag = "library-pile"
private val MoreTouch = 48.dp
