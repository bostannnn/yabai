package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.collectAsState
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
import com.example.unifiedreader.feature.annotations.HighlightProjection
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
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.combine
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
    val key = remember(item.id, item.sourceType, item.libraryId, item.remoteFileId) { AnnotationItem(item) }
    val modelKey = "epub-highlights:$key"
    val owner = if (store == null) {
        hiltViewModel<EpubHighlightsViewModel>(key = modelKey)
    } else {
        viewModel(key = modelKey) { EpubHighlightsViewModel(store) }
    }
    val sync = owner.sync?.takeIf { it.source == item.sourceType }
    val account = if (sync == null) null else sync.owners.collectAsState(initial = sync.owner).value
    val highlights = remember(owner, key, account) { owner.highlights(key.copy(owner = account), colors) }
    DisposableEffect(highlights, toast) {
        highlights.toast = toast?.let { it::show }
        onDispose { highlights.toast = null }
    }
    LaunchedEffect(highlights) { highlights.observe() }
    LaunchedEffect(highlights) {
        highlights.projections.value = runSuspendCatching { owner.refresh(item) }.getOrNull().orEmpty()
    }
    return highlights
}

/** One open book. A pending edit finishes on the host's scope even if the sheet has left. */
internal class EpubHighlights(
    private val store: AnnotationStore,
    val item: AnnotationItem,
    private val colors: ReaderPageColorPreferencesStore,
    private val scope: CoroutineScope,
    var toast: ((AppToastMessage) -> Unit)?,
    private val undoScope: CoroutineScope = scope,
) {
    private data class Book(val marks: List<Annotation>, val chapters: List<AnnotationChapter>)

    private var book by mutableStateOf(Book(emptyList(), emptyList()))
    val notice get() = highlightNotice(item.sourceType, book.marks)
    val marks get() = book.marks
    val chapters get() = book.chapters
    var panel by mutableStateOf<HighlightPanel?>(null)
        private set
    private val editor get() = panel as? HighlightPanel.Editor
    internal var invalidated = false
    private var lastColor: AnnotationColor? = null
    private var pendingNote: Job? = null
    private var draft: HighlightDraft? = null

    val projections = MutableStateFlow<Map<String, HighlightProjection>>(emptyMap())
    val locators = MutableStateFlow<EpubHighlightLocators?>(null)

    suspend fun observe() {
        try {
            combine(store.observe(item), locators, projections) { rows, resolver, projected ->
                val placed = resolver?.locate(rows, store, projected) ?: rows.map { it.withoutUncheckedLocator() }
                Book(placed, placed.byChapter())
            }.flowOn(Dispatchers.Default).collect { next ->
                book = next
                val open = editor ?: return@collect
                val fresh = next.marks.firstOrNull { it.id == open.mark.id }
                if (fresh == null) panel = null else open.refresh(fresh)
            }
        } finally {
            book = Book(emptyList(), emptyList())
            panel = null
        }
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
            if (invalidated) return@write
            val mark = store.add(item, measured, color)
            if (invalidated) return@write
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
        val open = editor?.takeIf { it.mark.id == id } ?: return
        open.type(note)
        draft = HighlightDraft(open, open.base, note)
        pendingNote?.cancel()
        pendingNote = scope.launch {
            delay(NoteDelayMillis)
            flushNote()
        }
    }

    private fun flushNote() {
        val pending = draft ?: return
        draft = null
        write { pending.save(store) }
    }

    fun dismiss() {
        pendingNote?.cancel()
        flushNote()
        panel = null
    }

    fun delete(id: String) {
        val unsaved = draft?.takeIf { it.base.id == id }
        if (unsaved != null) {
            pendingNote?.cancel()
            pendingNote = null
            draft = null
        }
        // Removing the adaptive sheet unregisters its toast host. The reader host clears the dock.
        panel = null
        val host = toast
        write("Couldn’t delete the highlight. Try again.") {
            unsaved?.save(store)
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

internal fun EpubHighlights.invalidate() {
    invalidated = true
    dismiss()
}

internal fun EpubHighlights.reportError(message: String) {
    toast?.invoke(AppToastMessage(message, AppToastIcon.Error))
}

private const val NoteDelayMillis = 350L
internal const val HighlightFailed = "Couldn't highlight this selection."
