package com.example.unifiedreader.feature.reader.epub

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.view.ActionMode
import android.view.Menu
import android.view.MenuItem
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.pointerInput
import com.example.unifiedreader.feature.translation.ReaderTextSelection
import com.example.unifiedreader.feature.translation.TranslationSession
import com.example.unifiedreader.feature.translation.TranslationState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.ExperimentalReadiumApi

/**
 * What the reader does with selected text. With [openOnSelect] the card opens as you select and
 * follows the handles ([onFollow]); otherwise the toolbar's Translate opens it ([onTranslate]).
 * [isOpen]: the card or sheet shows now; when it closes the page's selection is cleared.
 * [onCleared]: the selection went away (a tap on the page, Copy).
 */
internal class EpubSelectionTranslation(
    val openOnSelect: Boolean,
    val isOpen: Boolean,
    val onTranslate: (ReaderTextSelection) -> Unit,
    val onFollow: (ReaderTextSelection) -> Unit,
    val onCleared: () -> Unit,
)

/** The reader's [EpubSelectionTranslation] for an open [session]; [hideChrome] hides its bars. */
internal fun epubSelectionTranslation(
    session: TranslationSession,
    state: TranslationState?,
    isOpen: Boolean,
    hideChrome: () -> Unit,
) = EpubSelectionTranslation(
    openOnSelect = state?.preferences?.openOnSelect ?: true,
    isOpen = isOpen,
    onTranslate = { selection ->
        hideChrome()
        session.open(selection)
    },
    onFollow = { selection ->
        hideChrome()
        session.follow(selection)
    },
    onCleared = {
        if (session.current.value?.selection?.followsSelection == true) session.close()
    },
)

/**
 * The toolbar over selected text. Readium hands the whole menu to the app, so without this the
 * toolbar is empty. Saving a highlight finishes the mode only after reading the range.
 * Translate appears when the card does not open automatically. [onSelectionChanged] reports true
 * when the toolbar opens or a handle moves, false on dismissal. [delegate] tells the page curl
 * when a selection is open.
 */
internal class EpubSelectionActionModeCallback(
    private val delegate: ActionMode.Callback,
    private val canTranslate: () -> Boolean,
    private val onHighlight: ((withNote: Boolean, finish: () -> Unit) -> Unit)?,
    private val onTranslate: () -> Unit,
    private val onCopy: () -> Unit,
    private val onSelectionChanged: (Boolean) -> Unit,
) : ActionMode.Callback {
    private var saving: ActionMode? = null

    override fun onCreateActionMode(mode: ActionMode, menu: Menu): Boolean {
        delegate.onCreateActionMode(mode, menu)
        if (onHighlight != null) {
            menu.add(Menu.NONE, HighlightItemId, 0, "Highlight")
            menu.add(Menu.NONE, NoteItemId, 1, "Note")
        }
        if (canTranslate()) menu.add(Menu.NONE, TranslateItemId, TranslateOrder, TranslateLabel)
        menu.add(Menu.NONE, CopyItemId, CopyOrder, android.R.string.copy)
        onSelectionChanged(true)
        return true
    }

    override fun onPrepareActionMode(mode: ActionMode, menu: Menu): Boolean {
        onSelectionChanged(true)
        return delegate.onPrepareActionMode(mode, menu)
    }

    override fun onActionItemClicked(mode: ActionMode, item: MenuItem): Boolean {
        if (onHighlight != null && (item.itemId == HighlightItemId || item.itemId == NoteItemId)) {
            if (saving !== mode) {
                saving = mode
                onHighlight.invoke(item.itemId == NoteItemId, mode::finish)
            }
        } else {
            when (item.itemId) {
                TranslateItemId -> onTranslate()
                CopyItemId -> onCopy()
                else -> return delegate.onActionItemClicked(mode, item)
            }
            mode.finish()
        }
        return true
    }

    override fun onDestroyActionMode(mode: ActionMode) {
        if (saving === mode) saving = null
        delegate.onDestroyActionMode(mode)
        onSelectionChanged(false)
    }

    private companion object {
        const val HighlightItemId = 0x7EAD03
        const val NoteItemId = 0x7EAD04
        const val TranslateOrder = 2
        const val CopyOrder = 3
        const val TranslateItemId = 0x7EAD01
        const val CopyItemId = 0x7EAD02
        const val TranslateLabel = "Translate"
    }
}

/**
 * Turns the toolbar's signals into the translation card's: Translate opens it, a changed
 * selection (once no finger is on the page and the selection rests) updates it, and a
 * selection that is gone, or a card that closed, clears the other side. Kept out of the
 * navigator host, which is long enough.
 */
internal class EpubSelectionFollower(
    private val scope: CoroutineScope,
    private val navigator: () -> EpubNavigatorFragment?,
    private val bookLanguage: String?,
    private val translation: () -> EpubSelectionTranslation?,
) {
    private var followJob: Job? = null
    private var clearJob: Job? = null
    private var wasShown = false
    private val fingerOnPage = MutableStateFlow(false)

    /**
     * A finger is on the page or has left it ([observeEpubPageTouches]). A long press that drags
     * the selection on keeps its finger on the page, and the card must not open or move under it.
     * Handles live in their own windows, so their drags never show here.
     */
    fun pageTouched(down: Boolean) {
        fingerOnPage.value = down
    }

    fun translate() {
        scope.withCurrentSelection(navigator(), bookLanguage) { selection -> translation()?.onTranslate?.invoke(selection) }
    }

    /** Highlight owns the range now. Closing a following translation must not clear the pager's selection. */
    fun highlightStarted() {
        followJob?.cancel()
        wasShown = false
        translation()?.onCleared?.invoke()
    }

    fun selectionChanged() {
        clearJob?.cancel()
        if (translation()?.openOnSelect != true) return
        // Wait for the finger to leave the page and the selection to rest, so the card neither
        // covers the text being selected nor chases every step.
        followJob?.cancel()
        followJob = scope.withCurrentSelection(
            navigator(),
            bookLanguage,
            follows = true,
            waitBeforeReading = {
                do {
                    fingerOnPage.first { down -> !down }
                    delay(FollowDelayMillis)
                } while (fingerOnPage.value)
            },
        ) { selection ->
            translation()?.onFollow?.invoke(selection)
        }
    }

    fun selectionCleared() {
        // Letting go of a handle closes the toolbar and opens it again at once;
        // only a toolbar that stays closed means the selection went away.
        clearJob?.cancel()
        clearJob = scope.launch {
            delay(GoneDelayMillis)
            followJob?.cancel()
            translation()?.onCleared?.invoke()
        }
    }

    /** The card or sheet showing or not: when it closes, the words stop being selected too. */
    fun translationShown(shown: Boolean) {
        if (wasShown && !shown) {
            followJob?.cancel()
            navigator()?.clearSelection()
        }
        wasShown = shown
    }

    private companion object {
        /** How long a selection rests before the card follows it: long enough to skip a handle's steps. */
        const val FollowDelayMillis = 300L

        /** How long the toolbar may stay closed before the selection counts as gone. */
        const val GoneDelayMillis = 250L
    }
}

/**
 * Reads what is selected now, with its place on screen in window pixels, then runs [block].
 * [follows]: the card follows this selection, so it stays selected at any length.
 * [waitBeforeReading] runs first (the follower waits there for the finger and the selection to rest).
 */
@OptIn(ExperimentalReadiumApi::class)
internal fun CoroutineScope.withCurrentSelection(
    navigator: EpubNavigatorFragment?,
    bookLanguage: String?,
    follows: Boolean = false,
    waitBeforeReading: suspend () -> Unit = {},
    block: (ReaderTextSelection) -> Unit,
): Job? {
    val fragment = navigator ?: return null
    return launch {
        waitBeforeReading()
        val selection = fragment.currentSelection() ?: return@launch
        val text = selection.locator.text.highlight?.takeIf { it.isNotBlank() } ?: return@launch
        val origin = IntArray(2).also { fragment.view?.getLocationInWindow(it) }
        val bounds = selection.rect?.let { rect ->
            Rect(rect.left + origin[0], rect.top + origin[1], rect.right + origin[0], rect.bottom + origin[1])
        }
        val read = ReaderTextSelection(
            text = text,
            before = selection.locator.text.before.orEmpty(),
            after = selection.locator.text.after.orEmpty(),
            bookLanguage = bookLanguage,
            bounds = bounds,
            followsSelection = follows,
        )
        // The sheet doesn't point at the text, and the WebView's handles would float over it.
        if (!read.isShort && !follows) fragment.clearSelection()
        block(read)
    }
}

internal fun Context.copyToClipboard(text: String) {
    val clipboard = getSystemService(ClipboardManager::class.java) ?: return
    clipboard.setPrimaryClip(ClipData.newPlainText(null, text))
}

/**
 * Tells [follower] when a finger is on the page, without taking any touch from the page: it
 * looks first ([PointerEventPass.Initial]) and consumes nothing.
 */
internal fun Modifier.observeEpubPageTouches(follower: EpubSelectionFollower): Modifier =
    pointerInput(follower) {
        awaitEachGesture {
            awaitFirstDown(requireUnconsumed = false, pass = PointerEventPass.Initial)
            follower.pageTouched(true)
            try {
                do {
                    val event = awaitPointerEvent(PointerEventPass.Initial)
                } while (event.changes.any { change -> change.pressed })
            } finally {
                follower.pageTouched(false)
            }
        }
    }
