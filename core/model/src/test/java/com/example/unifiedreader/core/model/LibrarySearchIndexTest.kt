package com.example.unifiedreader.core.model

import org.junit.Assert.assertEquals
import org.junit.Assert.assertSame
import org.junit.Test

class LibrarySearchIndexTest {
    @Test
    fun `each book field is normalized once across successive queries`() {
        val book = book("Café Noir").copy(
            description = "Memoirs",
            bookMetadata = BookMetadata(author = "Alice", tags = listOf("Japan")),
        )
        val calls = mutableListOf<String>()
        val index = LibrarySearchIndex(listOf(book)) { value ->
            calls += value
            value.normalizedSearchText()
        }

        for (query in listOf("a", "al", "alice", "ja", "mem", "café", "epub")) {
            assertEquals(query, listOf(book), index.search(query) {})
        }
        assertEquals(listOf("Café Noir", "Alice", "Memoirs", "EPUB", "Japan"), calls)
    }

    @Test
    fun `indexed results match the old order including an empty query`() {
        val tag = book("Elsewhere").copy(bookMetadata = BookMetadata(tags = listOf("Café", "Japan")))
        val author = book("Notes").copy(bookMetadata = BookMetadata(author = "Café"))
        val prefix = book("Café Noir")
        val exact = book("CAFÉ")
        val substring = book("Decafé")
        val items = listOf(tag, author, prefix, exact, substring)
        val index = LibrarySearchIndex(items)
        val ranked = listOf(exact, prefix, substring, author, tag)
        val examples = mapOf(
            "" to items,
            "  " to items,
            "cafe\u0301" to ranked,
            "CaFÉ" to ranked,
            "cafe" to ranked,
            "decafe" to listOf(substring),
            "ca   no" to listOf(prefix),
            "JAPAN" to listOf(tag),
        )

        for ((query, expected) in examples) {
            val actual = index.search(query) {}
            assertEquals(query, applyLibrarySearch(items, query), actual)
            assertEquals(query, expected, actual)
        }
        assertSame(items, index.search("") {})
    }

    private fun book(title: String) = ReadableItem(
        id = title, sourceType = SourceType.GRIMMORY, libraryId = "library", title = title, format = FormatType.EPUB,
    )
}
