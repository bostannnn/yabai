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
import kotlinx.coroutines.test.runTest
import org.json.JSONObject
import org.readium.r2.shared.publication.Manifest
import org.readium.r2.shared.publication.Publication
import com.example.unifiedreader.feature.annotations.HighlightProjection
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
        for (source in listOf(SourceType.KAVITA, SourceType.GRIMMORY)) {
            assertEquals("Highlights stay on this device for now. They aren’t on the server yet.", highlightNotice(source))
        }
        assertNull(highlightNotice(SourceType.BOOKORBIT))
        val book = mark.item.copy(sourceType = SourceType.BOOKORBIT)
        val old = mark.copy(item = book, passage = passage.copy(cfi = "Sample"))
        assertEquals("Some highlights stay on this device.", highlightNotice(SourceType.BOOKORBIT, listOf(old)))
        assertEquals(old, old.withoutUncheckedLocator())
        val owned = mark.copy(item = book.copy(owner = "account"))
        assertEquals("Some highlights stay on this device.", highlightNotice(SourceType.BOOKORBIT, listOf(owned)))
        assertNull(highlightNotice(SourceType.BOOKORBIT, listOf(owned.copy(passage = old.passage))))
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
    fun pulledLocatorUsesQuoteContextAndCachesFailuresPerFile() {
        val base = checkNotNull(deserializeLocator(passage.locatorJson))
        val progress = EpubBookProgress(10, emptyList(), emptyList())
        val range = checkNotNull(parseCfiRange("epubcfi(/6/2!/4/2,/1:7,/1:13)"))
        val chapter = checkNotNull(CfiChapter.parse("<html><head/><body><p>Sample A road ahead</p></body></html>"))
        var reads = 0
        fun resolve(input: HighlightPassage, file: String) = input.locateQuote(file) {
            reads++
            chapter.resolve(range, input.text)?.let { base.atQuote(it, 0, progress, 1) }
        }
        val server = passage.copy(locatorJson = "", resolvedFile = "")
        val found = resolve(server, "Sample file")
        assertEquals(found, resolve(found, "Sample file"))
        assertEquals(1, reads)
        val locator = checkNotNull(mark.copy(passage = found).decoration(ReaderPageColor.Black)).locator
        assertEquals("part.xhtml", locator.href.toString())
        assertEquals("Sample ", locator.text.before)
        assertEquals(" ahead", locator.text.after)
        assertEquals("A road", locator.text.highlight)
        assertTrue(found.progression > 0.0)
        val missing = resolve(found.copy(text = "Sample mismatch"), "Sample replacement")
        assertNull(mark.copy(passage = missing).decoration(ReaderPageColor.Black))
        assertEquals(missing, resolve(missing, "Sample replacement"))
        assertEquals(2, reads)
    }

    @Test
    fun publicationReplacementNeedsAProjectionAndRechecksTheWords() = runTest {
        val json = """{"metadata":{"title":"Sample"},"readingOrder":[{"href":"part.xhtml","type":"application/xhtml+xml"}]}"""
        val publication = Publication(manifest = checkNotNull(Manifest.fromJSON(JSONObject(json))))
        val progress = EpubBookProgress(10, emptyList(), emptyList(), spineOrdinals = mapOf("part.xhtml" to 1))
        val cfi = "epubcfi(/6/2!/4/2,/1:7,/1:13)"
        val captured = mark.copy(
            item = mark.item.copy(sourceType = SourceType.BOOKORBIT, fileId = "12"),
            passage = passage.copy(fileId = "12", cfi = cfi), remoteId = "5",
        )
        suspend fun locate(file: String, body: String, projected: Boolean = false): Decoration? {
            val resolver = EpubHighlightLocators(publication, progress) {
                "<html><head/><body><p>$body</p></body></html>".encodeToByteArray()
            }
            val projections = if (projected) mapOf("5" to HighlightProjection(file, cfi, "12", cfi)) else emptyMap()
            val open = captured.copy(item = captured.item.copy(fileId = file))
            return resolver.locate(listOf(open), null, projections).single().decoration(ReaderPageColor.Black)
        }
        val text = "Sample A road ahead A road"
        assertEquals(" ahead A road", locate("12", text)?.locator?.text?.after)
        assertNull(locate("15", text))
        assertEquals("A road", locate("15", text, true)?.locator?.text?.highlight)
        assertNull(locate("15", "Sample B road ahead A road", true))
        assertNull(locate("12", "Sample <![CDATA[A road]]> ahead A road"))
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
