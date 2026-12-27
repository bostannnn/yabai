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
    val window = modifier.libraryFoldWindow(page.fold, gap)
    if (page.waitingForGrid) Spacer(window.testTag(LibraryPileTag))
    else LibraryPileTouches(page.reading, page.metrics, touch, OpenAnything, window, top = LibraryFoldBar)
}

/** The touches of the books in [place], for an area that starts [top] below the status bar. */
@Composable
internal fun LibraryPileTouches(
    reading: LibraryPiledBooks,
    place: LibraryPilePlace,
    touch: LibraryPileTouch,
    invitation: String,
    modifier: Modifier = Modifier,
    top: Dp = 0.dp,
    hasDetails: Boolean = true,
    emptyTitle: String = NothingInProgress,
) {
    val window = modifier.testTag(LibraryPileTag)
    if (reading.books.isEmpty()) {
        val says = if (reading.isLoading) "Loading the books you are reading" else "$emptyTitle. $invitation"
        Spacer(window.semantics { contentDescription = says })
        return
    }
    val openDetails = rememberBookDetails({ touch.jacket }, reading::showDetails)
    val interaction = remember { MutableInteractionSource() }
    val focused by interaction.collectIsFocusedAsState()
    SideEffect { touch.focused = focused }
    DisposableEffect(touch) { onDispose { touch.pressed = false } }
    Box(window) {
        Box(
            Modifier.fillMaxSize()
                .appCoverPileSwipe(reading.pile, place.cover.width)
                .pileTaps(reading, place, top, touch, openDetails.takeIf { hasDetails })
                .onKeyEvent { event -> reading.key(event) }
                .focusable(interactionSource = interaction)
                .appCoverPileSemantics(reading.pile) { index -> reading.words.getOrNull(index)?.spoken.orEmpty() }
                .semantics {
                    contentDescription = reading.description
                    onClick(reading.words.getOrNull(reading.pile.settled)?.action) { reading.readFront(); true }
                    if (hasDetails) onLongClick("Details") { openDetails(); true }
                },
        )
        if (hasDetails) AppIconButton(
            onClick = openDetails,
            modifier = Modifier.align(Alignment.TopCenter).pileMorePlace(place, top).size(MoreTouch)
                .semantics { contentDescription = "Details" },
        ) {}
    }
}

/** The icon is drawn with the words. This is its touch, at the same place. */
private fun Modifier.pileMorePlace(place: LibraryPilePlace, top: Dp) = layout { measurable, constraints ->
    val button = measurable.measure(constraints.copy(minWidth = 0, minHeight = 0))
    layout(button.width, button.height) {
        val aside = min(place.width, WidestWords) / 2 - MoreInset - MoreIcon / 2
        val down = place.wordsTop + place.titleLine / 2 - top
        button.placeRelative(aside.roundToPx(), down.roundToPx() - button.height / 2)
    }
}

/** A tap reads the book in front; on a cover beside it, it brings that one to the front. */
@Composable
private fun Modifier.pileTaps(
    reading: LibraryPiledBooks,
    place: LibraryPilePlace,
    top: Dp,
    touch: LibraryPileTouch,
    openDetails: (() -> Unit)?,
): Modifier {
    val haptics = LocalHapticFeedback.current
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1 else -1
    val details by rememberUpdatedState(openDetails)
    return pointerInput(reading, place, top, toEnd) {
        fun booksAside(at: Offset): Int? = place.booksAside((at.x - size.width / 2).toDp() * toEnd, at.y.toDp() + top)
        var start = Offset.Zero
        detectTapGestures(
            onPress = { at ->
                start = at
                touch.pressed = booksAside(at) == 0
                tryAwaitRelease()
                touch.pressed = false
            },
            onLongPress = { at ->
                if (details != null && booksAside(at) == 0) {
                    haptics.performHapticFeedback(HapticFeedbackType.LongPress)
                    details?.invoke()
                }
            },
            onTap = { at ->
                // A swipe so quick that nothing came between its start and its end is still not a tap.
                val stayed = (at - start).getDistance() <= viewConfiguration.touchSlop
                when (val aside = booksAside(at).takeIf { stayed }) {
                    null -> Unit
                    0 -> reading.readFront()
                    else -> reading.pile.turnBy(aside)
                }
            },
        )
    }
}

private fun LibraryPiledBooks.key(event: KeyEvent): Boolean {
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
