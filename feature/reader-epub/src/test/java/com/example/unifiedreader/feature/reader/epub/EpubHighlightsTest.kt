package com.example.unifiedreader.feature.reader.epub

import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.ui.components.AppHighlightColors
import com.example.unifiedreader.ui.theme.ReaderPageColor
import java.time.LocalDate
import java.time.ZoneOffset
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.readium.r2.navigator.Decoration
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class EpubHighlightsTest {
    private val date = LocalDate.of(2026, 3, 3)
    private val created = date.atStartOfDay().toInstant(ZoneOffset.UTC).toEpochMilli()
    private val passage = HighlightPassage(
        locatorJson = """{"href":"part.xhtml","type":"application/xhtml+xml","text":{"highlight":"A road"}}""",
        text = "A road", progression = 0.3, chapterTitle = "Chapter 4",
    )
    private val mark = Annotation(
        "mark-1", AnnotationItem("item", SourceType.LOCAL, "local"), passage, AnnotationColor.Blue, null, created, created,
    )

    @Test
    fun deviceNoticeOnlyAppearsForServerBooks() {
        for (source in listOf(SourceType.BOOKORBIT, SourceType.KAVITA, SourceType.GRIMMORY)) {
            assertEquals("Highlights stay on this device for now. They aren’t on the server yet.", highlightNotice(source))
        }
        assertNull(highlightNotice(SourceType.LOCAL))
    }

    @Test
    fun removalToastOffersUndo() {
        var restored = false
        val toast = highlightRemoved { restored = true }
        assertEquals("Undo", toast.actionLabel)
        assertFalse(restored)
        checkNotNull(toast.onAction).invoke()
        assertTrue(restored)
    }

    @Test
    fun stableIdsAndPageTintsEvenWithoutCfi() {
        for (page in ReaderPageColor.entries) {
            for (color in AnnotationColor.entries) {
                val decoration = checkNotNull(mark.copy(color = color).decoration(page))
                assertEquals(mark.id, decoration.id)
                assertEquals(passage.text, decoration.locator.text.highlight)
                val style = decoration.style as Decoration.Style.Highlight
                assertEquals(AppHighlightColors.valueOf(color.name).tint(page).toArgb(), style.tint)
                assertFalse(style.isActive)
            }
        }
    }

    @Test
    fun aNoteAddsTheActiveUnderlineAndAnInvalidLocatorIsSkipped() {
        val noted = checkNotNull(mark.copy(note = "Remember").decoration(ReaderPageColor.Black))
        assertTrue((noted.style as Decoration.Style.Highlight).isActive)
        assertNull(mark.copy(passage = passage.copy(locatorJson = "broken")).decoration(ReaderPageColor.Paper))
    }

    @Test
    fun metadataUsesCreationDayAndOmitsAMissingChapter() {
        assertEquals("Chapter 4 · today", mark.rowMetadata(date, ZoneOffset.UTC))
        assertEquals("Chapter 4 · yesterday", mark.rowMetadata(date.plusDays(1), ZoneOffset.UTC))
        val unknown = mark.copy(passage = passage.copy(chapterTitle = null))
        assertEquals("3 Mar", unknown.rowMetadata(date.plusDays(2), ZoneOffset.UTC))
    }
}
