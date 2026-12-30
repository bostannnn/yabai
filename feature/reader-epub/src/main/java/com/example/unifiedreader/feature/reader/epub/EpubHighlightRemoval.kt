package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationUndo
import com.example.unifiedreader.ui.components.AppToastIcon
import com.example.unifiedreader.ui.components.AppToastMessage
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

internal fun highlightNotice(source: SourceType, marks: List<Annotation> = emptyList()): String? = when (source) {
    SourceType.BOOKORBIT -> if (marks.any { it.item.owner == null || it.remoteId == null && it.passage.cfi.isNullOrBlank() }) {
        "Some highlights stay on this device."
    } else null
    SourceType.GRIMMORY, SourceType.KAVITA ->
        "Highlights stay on this device for now. They aren’t on the server yet."
    else -> null
}

internal fun highlightRemoved(undo: () -> Unit) = AppToastMessage(
    text = "Highlight deleted",
    icon = AppToastIcon.Removed,
    actionLabel = "Undo",
    onAction = undo,
)

internal fun ((AppToastMessage) -> Unit).offerHighlightUndo(undo: AnnotationUndo, scope: CoroutineScope) {
    invoke(highlightRemoved {
        scope.launch(Dispatchers.Main.immediate) {
            runSuspendCatching { undo.restore() }.onFailure {
                this@offerHighlightUndo.invoke(AppToastMessage("Couldn’t restore the highlight.", AppToastIcon.Error))
            }
        }
    })
}
