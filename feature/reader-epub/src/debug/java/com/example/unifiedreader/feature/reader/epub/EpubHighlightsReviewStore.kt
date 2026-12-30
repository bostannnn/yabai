package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.annotations.AnnotationUndo
import com.example.unifiedreader.feature.annotations.HighlightPassage
import java.util.UUID
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.flow.update

/** The review host has no database or publication. */
internal class EpubHighlightsReviewStore : AnnotationStore {
    private val marks = MutableStateFlow<List<Annotation>>(emptyList())

    override fun observe(item: AnnotationItem) = marks.map { rows ->
        rows.filter { it.item == item }.sortedBy { it.passage.progression }
    }

    override suspend fun add(item: AnnotationItem, passage: HighlightPassage, color: AnnotationColor): Annotation {
        val now = System.currentTimeMillis()
        val mark = Annotation(UUID.randomUUID().toString(), item, passage, color, null, now, now)
        marks.update { it + mark }
        return mark
    }

    override suspend fun changeColor(id: String, color: AnnotationColor) {
        marks.update { rows -> rows.map { if (it.id == id) it.copy(color = color) else it } }
    }

    override suspend fun changeNote(id: String, note: String?) {
        marks.update { rows -> rows.map { if (it.id == id) it.copy(note = note) else it } }
    }

    override suspend fun delete(id: String): AnnotationUndo? {
        val mark = marks.value.firstOrNull { it.id == id } ?: return null
        marks.update { rows -> rows.filterNot { it.id == id } }
        return AnnotationUndo { marks.update { rows -> if (rows.any { it.id == id }) rows else rows + mark } }
    }
}
