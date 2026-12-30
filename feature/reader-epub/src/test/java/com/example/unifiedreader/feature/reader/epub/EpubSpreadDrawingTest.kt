package com.example.unifiedreader.feature.reader.epub

import java.io.File
import org.junit.Assert.assertFalse
import org.junit.Test

class EpubSpreadDrawingTest {
    @Test
    fun `the navigator draws no centre rule across a two page spread`() {
        val path = "src/main/java/com/example/unifiedreader/feature/reader/epub/ReadiumEpubNavigatorHost.kt"
        val host = listOf(File(path), File("feature/reader-epub", path)).first { it.isFile }.readText()
        val navigator = host.substringAfter("AndroidView(").substringBefore("factory =")
        assertFalse("The space between the columns belongs to the page", "drawLine(" in navigator)
    }
}
