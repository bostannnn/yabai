package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.viewmodel.compose.viewModel
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationChapter
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.annotations.byChapter
import com.example.unifiedreader.feature.reader.preferences.ReaderPageColorPreferencesStore
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.LocalAppToastState
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch

/** The factory passes its book-scoped controller to both the chrome and the fragment host. */
internal val LocalEpubHighlights = compositionLocalOf<EpubHighlights?> { null }

@Composable
internal fun rememberEpubHighlights(
    store: AnnotationStore?,
    item: ReadableItem,
    colors: ReaderPageColorPreferencesStore,
): EpubHighlights {
    val toast = LocalAppToastState.current
    val key = remember(item.id, item.sourceType, item.libraryId) { AnnotationItem(item) }
    val modelKey = "epub-highlights:$key"
    val owner = if (store == null) {
        hiltViewModel<EpubHighlightsViewModel>(key = modelKey)
    } else {
        viewModel(key = modelKey) { EpubHighlightsViewModel(store) }
    }
    val highlights = remember(owner) { owner.highlights(key, colors) }
    DisposableEffect(highlights, toast) {
        highlights.toast = toast?.let { it::show }
        onDispose { highlights.toast = null }
    }
    LaunchedEffect(highlights) { highlights.observe() }
    return highlights
}

internal sealed interface HighlightPanel {
    data object Book : HighlightPanel
    class Editor(mark: Annotation, val focusNote: Boolean) : HighlightPanel {
        var mark by mutableStateOf(mark)
    }
}

/** One open book. A pending edit finishes on the host's scope even if the sheet has left. */
internal class EpubHighlights(
    private val store: AnnotationStore,
    private val item: AnnotationItem,
    private val colors: ReaderPageColorPreferencesStore,
    private val scope: CoroutineScope,
    var toast: ((AppToastMessage) -> Unit)?,
    private val undoScope: CoroutineScope = scope,
) {
    private data class Book(val marks: List<Annotation>, val chapters: List<AnnotationChapter>)

    private var book by mutableStateOf(Book(emptyList(), emptyList()))
    val notice = highlightNotice(item.sourceType)
    val marks get() = book.marks
    val chapters get() = book.chapters
    var panel by mutableStateOf<HighlightPanel?>(null)
        private set
    private val editor get() = panel as? HighlightPanel.Editor
    private var lastColor: AnnotationColor? = null
    private var pendingNote: Job? = null
    private var draft: Pair<String, String>? = null

    suspend fun observe() {
        store.observe(item)
            .map { Book(it, it.byChapter()) }
            .flowOn(Dispatchers.Default)
            .collect { book = it }
    }

    fun showList() {
        panel = HighlightPanel.Book
    }

    fun open(id: String): Boolean {
        val mark = marks.firstOrNull { it.id == id } ?: return false
        panel = HighlightPanel.Editor(mark, focusNote = false)
        return true
    }

    fun add(
        passage: HighlightPassage,
        withNote: Boolean,
        measure: suspend () -> HighlightPassage = { passage },
        onSaved: () -> Unit = {},
    ) {
        val color = lastColor ?: AnnotationColor.fromValue(colors.pickFlow.value.highlightColor)
        write(HighlightFailed) {
            val measured = runSuspendCatching { measure() }.getOrDefault(passage)
            val mark = store.add(item, measured, color)
            if (withNote) panel = HighlightPanel.Editor(mark, focusNote = true)
            onSaved()
        }
    }

    fun recolor(mark: Annotation, color: AnnotationColor) {
        editor?.takeIf { it.mark.id == mark.id }?.let { it.mark = it.mark.copy(color = color) }
        lastColor = color
        colors.setHighlightColor(color.value)
        write { store.changeColor(mark.id, color) }
    }

    fun edit(id: String, note: String) {
        editor?.takeIf { it.mark.id == id }?.let { it.mark = it.mark.copy(note = note) }
        draft = id to note
        pendingNote?.cancel()
        pendingNote = scope.launch {
            delay(NoteDelayMillis)
            flushNote()
        }
    }

    private fun flushNote() {
        val (id, value) = draft ?: return
        draft = null
        write { store.changeNote(id, value) }
    }

    fun dismiss() {
        pendingNote?.cancel()
        flushNote()
        panel = null
    }

    fun delete(id: String) {
        val unsaved = draft?.takeIf { it.first == id }
        if (unsaved != null) {
            pendingNote?.cancel()
            pendingNote = null
            draft = null
        }
        if (editor?.mark?.id == id) panel = null
        val host = toast
        write("Couldn’t delete the highlight. Try again.") {
            if (unsaved != null) store.changeNote(id, unsaved.second)
            val undo = store.delete(id) ?: return@write
            host?.offerHighlightUndo(undo, undoScope)
        }
    }

    private fun write(error: String = "Couldn’t save highlight changes.", block: suspend () -> Unit) {
        scope.launch {
            runSuspendCatching { block() }.onFailure {
                reportError(error)
            }
        }
    }
}

internal fun EpubHighlights.reportError(message: String) {
    toast?.invoke(AppToastMessage(message, AppToastIcon.Error))
}

private const val NoteDelayMillis = 350L
internal const val HighlightFailed = "Couldn't highlight this selection."
