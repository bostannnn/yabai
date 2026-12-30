package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

/** Journal identity survives switching between a cached file and the server copy. */
data class AnnotationItem(
    val itemId: String, val sourceType: SourceType, val libraryId: String,
    val fileId: String? = null, val owner: String? = null,
) {
    constructor(item: ReadableItem) : this(
        item.id, item.sourceType, item.libraryId, item.remoteFileId.takeIf { item.sourceType == SourceType.BOOKORBIT },
    )
}

enum class AnnotationColor(val value: String) {
    Yellow("yellow"), Blue("blue"), Green("green"), Pink("pink");

    companion object {
        fun fromValue(value: String?): AnnotationColor = entries.firstOrNull { it.value == value } ?: Yellow
    }
}

/** Location data stays opaque to storage. Only the reader interprets the locator. */
data class HighlightPassage(
    val locatorJson: String,
    val text: String,
    val progression: Double,
    val chapterTitle: String? = null,
    val cfi: String? = null,
    // null for a captured locator, empty until a server range has been checked against this file.
    val resolvedFile: String? = null,
    val fileId: String? = null,
    val drawable: Boolean = true,
)

data class Annotation(
    val id: String,
    val item: AnnotationItem,
    val passage: HighlightPassage,
    val color: AnnotationColor,
    val note: String?,
    val createdAtEpochMillis: Long,
    val updatedAtEpochMillis: Long,
    val remoteId: String? = null,
    val receipt: String? = null,
)

const val MaxAnnotationCfiLength = 2000

internal val AnnotationOrder = compareBy<Annotation>(
    { it.passage.progression }, { it.createdAtEpochMillis }, { it.id },
)

data class AnnotationChapter(val title: String?, val highlights: List<Annotation>)

/** Group adjacent chapters only. Repeated titles such as "Interlude" must never reorder a book. */
fun List<Annotation>.byChapter(): List<AnnotationChapter> {
    val ordered = sortedWith(AnnotationOrder)
    return buildList {
        var start = 0
        while (start < ordered.size) {
            val title = ordered[start].passage.chapterTitle
            var end = start + 1
            while (end < ordered.size && ordered[end].passage.chapterTitle == title) end++
            add(AnnotationChapter(title, ordered.subList(start, end)))
            start = end
        }
    }
}
