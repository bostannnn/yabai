package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationStore

internal sealed interface HighlightPanel {
    data object Book : HighlightPanel

    class Editor(initial: Annotation, val focusNote: Boolean) : HighlightPanel {
        var mark by mutableStateOf(initial)
        var base = initial
            private set
        private var typing = false

        fun type(note: String) {
            typing = true
            mark = mark.copy(note = note)
        }

        fun refresh(incoming: Annotation) {
            if (!typing) {
                base = incoming
                mark = incoming
            }
        }

        fun saved(value: String, current: Annotation) {
            if (mark.note == value) {
                typing = false
                refresh(current)
            }
        }
    }
}

internal class HighlightDraft(
    private val editor: HighlightPanel.Editor,
    val base: Annotation,
    private val value: String,
) {
    suspend fun save(store: AnnotationStore) {
        editor.saved(value, store.saveDraft(base, value))
    }
}
