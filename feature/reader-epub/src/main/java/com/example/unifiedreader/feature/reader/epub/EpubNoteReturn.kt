package com.example.unifiedreader.feature.reader.epub

import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import com.example.unifiedreader.ui.components.LoopReaderPill
import com.example.unifiedreader.ui.theme.AppMotion
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.withContext
import org.readium.r2.navigator.Decoration
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.publication.Link
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.util.mediatype.MediaType

/** Where Go to note left from: the [locator], [page] and [progress] to return to, and the note's file ([noteHref]). */
internal data class EpubNoteReturn(
    val locator: Locator,
    val page: Int,
    val progress: Double,
    val noteHref: String,
)

/**
 * The way back once the note in [noteHref] opens from [page]. A note opened from the notes' own file
 * still leads back to the passage in the text, not to the note before it.
 */
internal fun EpubNoteReturn?.openingNote(
    noteHref: String,
    locator: Locator?,
    page: Int,
    progress: Double,
): EpubNoteReturn? {
    locator ?: return null
    val from = locator.href.removeFragment().toString()
    val amongNotes = this != null && from == this.noteHref && from != this.locator.href.removeFragment().toString()
    return if (amongNotes) this.copy(noteHref = noteHref) else EpubNoteReturn(locator, page, progress, noteHref)
}

/**
 * The visit to a note opened with Go to note. While it lasts ([place] isn't null) the pages shown are not
 * where you are in the book, so nothing saves them: a note that doesn't open has to end it ([refused]).
 */
@Stable
internal class EpubNoteVisit {
    var place by mutableStateOf<EpubNoteReturn?>(null)
        private set
    private var before: EpubNoteReturn? = null

    /** Starts the visit to [note], or returns false when its file isn't one of the book's pages ([readingOrder]). */
    fun open(
        readingOrder: List<Link>,
        note: Link,
        locator: Locator?,
        page: Int,
        progress: Double,
    ): Boolean {
        val file = note.url().removeFragment()
        // The book's own spelling of the address: the one the open page is reported with.
        val noteHref = readingOrder.map { it.url().removeFragment() }.firstOrNull { it.isEquivalent(file) }?.toString() ?: return false
        before = place?.takeIf { it.noteHref == locator?.href?.removeFragment()?.toString() }
        place = place.openingNote(noteHref, locator, page, progress)
        return true
    }

    /** The note didn't open after all: you are still where you were, in the text or at the note before. */
    fun refused() {
        place = before
    }

    /** Turning out of the note's file ends the visit. */
    fun moved(from: String?, to: String) {
        if (place?.noteHref == from && from != to) end()
    }

    fun end() {
        place = null
    }
}

/** Opens a note at the back of the book and marks it for a moment, so the eye finds it; [onRefused] when it can't. */
internal data class EpubNoteNavigationRequest(
    override val id: Int,
    val link: Link,
    val onRefused: () -> Unit,
) : EpubNavigationRequest

/** Back to a place the reader saved, such as the page a note was opened from. */
internal data class EpubLocatorNavigationRequest(
    override val id: Int,
    val locator: Locator,
) : EpubNavigationRequest

/**
 * The way back from a note opened with Go to note: a pill "Back to page 4" and the system Back, for as
 * long as you are in the note's file. The pill takes the dock's place, clear of the notes, and moves
 * above the dock while that is out ([dockVisible]). [onReturn] goes back; that, or turning out of the
 * file, ends it ([onEnd]). [covered] hides the pill under an open panel.
 */
@Composable
internal fun BoxScope.EpubNoteReturnPill(
    noteReturn: EpubNoteReturn?,
    currentHref: String?,
    covered: Boolean,
    dockVisible: Boolean,
    onReturn: (EpubNoteReturn) -> Unit,
    onEnd: () -> Unit,
) {
    var arrived by remember(noteReturn) { mutableStateOf(false) }
    // The page the pill names stays while it fades out, after the place itself is forgotten.
    val last = remember { arrayOfNulls<EpubNoteReturn>(1) }
    if (noteReturn != null) last[0] = noteReturn
    val latestEnd by rememberUpdatedState(onEnd)
    LaunchedEffect(noteReturn, currentHref) {
        val jump = noteReturn ?: return@LaunchedEffect
        if (currentHref == jump.noteHref) {
            arrived = true
        } else if (arrived) {
            latestEnd()
        }
    }
    val goBack = {
        noteReturn?.let(onReturn)
        onEnd()
    }
    BackHandler(enabled = noteReturn != null && arrived, onBack = goBack)
    val rise by animateDpAsState(
        targetValue = if (dockVisible) {
            LoopReaderDefaults.barHeight + AppLayout.gridGap
        } else {
            (LoopReaderDefaults.barHeight - LoopReaderDefaults.pillHeight) / 2
        },
        animationSpec = AppMotion.spatial(),
        label = "noteReturnRise",
    )
    AnimatedVisibility(
        visible = noteReturn != null && arrived && !covered,
        enter = fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = Modifier.align(Alignment.BottomCenter).windowInsetsPadding(WindowInsets.displayCutout)
            .padding(bottom = LoopReaderDefaults.dockInset + rise),
    ) {
        LoopReaderPill(
            label = epubNoteReturnLabel(last[0]?.page ?: 0),
            icon = AppIcons.ArrowBack,
            onClick = goBack,
            modifier = Modifier.semantics { liveRegion = LiveRegionMode.Polite },
        )
    }
}

internal fun epubNoteReturnLabel(page: Int): String = if (page > 0) "Back to page $page" else "Back to where you were"

/**
 * Highlights the note [link] points at for [EpubNoteMarkMillis], once its page has drawn. On the main
 * thread by name: Readium leaves it while it compares decorations, then speaks to the page's WebView.
 */
internal suspend fun EpubNavigatorFragment.markEpubNote(
    link: Link,
    tint: Int,
) = withContext(Dispatchers.Main) {
    val fragment = link.url().fragment ?: return@withContext
    val locator = Locator(
        href = link.url().removeFragment(),
        mediaType = MediaType.XHTML,
        locations = Locator.Locations(fragments = listOf(fragment)),
    )
    delay(EpubNoteMarkDelayMillis)
    applyDecorations(listOf(Decoration(id = "note", locator = locator, style = Decoration.Style.Highlight(tint = tint))), EpubNoteMarkGroup)
    delay(EpubNoteMarkMillis)
    applyDecorations(emptyList(), EpubNoteMarkGroup)
}

private const val EpubNoteMarkGroup = "note-jump"
private const val EpubNoteMarkDelayMillis = 300L
private const val EpubNoteMarkMillis = 1_600L
