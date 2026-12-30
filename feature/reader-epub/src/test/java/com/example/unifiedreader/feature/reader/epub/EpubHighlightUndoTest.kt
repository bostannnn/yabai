package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.annotations.AnnotationUndo
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageColorPreferencesStore
import com.example.unifiedreader.ui.components.AppToastMessage
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class EpubHighlightUndoTest {
    private val item = AnnotationItem("Sample", SourceType.BOOKORBIT, "Sample")
    private val passage = HighlightPassage("{}", "Sample text", 0.3, "Sample chapter")
    private val mark = Annotation("Sample", item, passage, AnnotationColor.Blue, "Sample note", 1, 1)

    @OptIn(ExperimentalCoroutinesApi::class)
    @Test
    fun undoFromHostAfterSheetDismissalRestoresTheDeletedHighlight() = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        try {
            val store = Marks(mark)
            var offered: AppToastMessage? = null
            val highlights = EpubHighlights(store, item, InMemoryReaderPageColorPreferencesStore(), this, { offered = it })
            highlights.showList()
            highlights.delete(mark.id)
            assertNull(highlights.panel)
            highlights.toast = null
            testScheduler.runCurrent()
            assertNull(highlights.panel)
            assertNull(store.value)
            checkNotNull(offered?.onAction).invoke()
            testScheduler.runCurrent()
            assertEquals(mark, store.value)
        } finally {
            Dispatchers.resetMain()
        }
    }

    @Test
    fun changingAccountDuringMeasurementInvalidatesTheCapture() = runTest {
        val store = Marks(null)
        val first = item.copy(owner = "Sample first")
        val highlights = EpubHighlights(store, first, InMemoryReaderPageColorPreferencesStore(), this, null)
        highlights.add(passage, withNote = true, measure = {
            highlights.invalidate()
            passage
        })
        testScheduler.runCurrent()
        assertEquals(0, store.saves)
        assertNull(highlights.panel)
    }

    @Test
    fun untouchedEditorRefreshesWhileTypingKeepsItsBase() {
        val editor = HighlightPanel.Editor(mark, false)
        val newer = mark.copy(note = "Sample newer")
        editor.refresh(newer)
        assertEquals(newer, editor.mark)
        editor.type("Sample draft")
        editor.refresh(newer.copy(note = "Sample server"))
        assertEquals("Sample draft", editor.mark.note)
        assertEquals(newer, editor.base)
    }

    private class Marks(var value: Annotation?) : AnnotationStore {
        override fun observe(item: AnnotationItem) = flowOf(listOfNotNull(value))
        var saves = 0
        override suspend fun add(item: AnnotationItem, passage: HighlightPassage, color: AnnotationColor): Annotation {
            saves++
            return Annotation("Sample", item, passage, color, null, 1, 1)
        }
        override suspend fun changeColor(id: String, color: AnnotationColor): Unit = error("Unexpected color")
        override suspend fun changeNote(id: String, note: String?): Unit = error("Unexpected note")
        override suspend fun delete(id: String): AnnotationUndo {
            val removed = checkNotNull(value)
            value = null
            return AnnotationUndo { value = removed }
        }
    }
}
