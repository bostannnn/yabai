package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotSame
import org.junit.Assert.assertSame
import org.junit.Test

class LibrarySeriesStateTest {
    @Test
    fun `index keeps both sources selections and issue maps separate`() {
        val kavita = issue(SourceType.KAVITA)
        val stump = issue(SourceType.STUMP)
        val index = LibrarySourceIndex.build(emptyList(), listOf(kavita, stump))
        val selections = mapOf(SourceType.KAVITA to "lib::series", SourceType.STUMP to "lib::series")
        assertEquals(listOf(kavita), index.sourceItems(SourceType.KAVITA, selections))
        assertEquals(listOf(stump), index.sourceItems(SourceType.STUMP, selections))
        assertEquals(mapOf("lib::series" to listOf(kavita)), index.issueGroupsFor(SourceType.KAVITA))
        assertEquals(mapOf("lib::series" to listOf(stump)), index.issueGroupsFor(SourceType.STUMP))
        assertEquals(emptyMap<String, List<ReadableItem>>(), index.issueGroupsFor(SourceType.GRIMMORY))
        assertEquals(emptyMap<String, List<ReadableItem>>(), index.issueGroupsFor(SourceType.LOCAL))
    }

    @Test
    fun `browse keys preserve all source prefixes and kavita only ordered scope`() {
        val computer = LibraryDerivedStateComputer()
        val scope = LibraryOrderedItemScope("list", emptyList())
        SourceType.entries.forEach { source ->
            val input = LibraryDerivedStateInput(
                selectedSource = source,
                libraries = emptyList(),
                items = emptyList(),
                selectedLibrarySortMode = LibrarySortMode.TITLE,
            )
            val prefix = source.name.lowercase()
            assertEquals("$prefix:root:$BROWSE_SUFFIX", computer.compute(input).libraryBrowseContextKey)
            val scopeKind = if (source == SourceType.KAVITA) "ordered:bGlzdA" else "root"
            assertEquals(
                "$prefix:$scopeKind:$BROWSE_SUFFIX",
                computer.compute(input.copy(orderedItemScope = scope)).libraryBrowseContextKey,
            )
            val selected = input.copy(selectedSeriesKeys = mapOf(source to "lib::series"), orderedItemScope = scope)
            val seriesKind = if (source == SourceType.KAVITA || source == SourceType.STUMP) {
                "series:bGliOjpzZXJpZXM"
            } else {
                "root"
            }
            assertEquals("$prefix:$seriesKind:$BROWSE_SUFFIX", computer.compute(selected).libraryBrowseContextKey)
        }
    }

    @Test
    fun `equal selection maps reuse cached state but the other source selection still keys it`() {
        val computer = LibraryDerivedStateComputer()
        val input = LibraryDerivedStateInput(
            selectedSource = SourceType.KAVITA,
            libraries = emptyList(),
            items = listOf(issue(SourceType.KAVITA)),
            selectedSeriesKeys = mapOf(SourceType.KAVITA to "lib::series", SourceType.STUMP to "other"),
        )
        val first = computer.compute(input)
        val equal = input.copy(selectedSeriesKeys = input.selectedSeriesKeys.toMap())
        assertSame(first, computer.compute(equal))
        val different = input.copy(selectedSeriesKeys = input.selectedSeriesKeys - SourceType.STUMP)
        assertNotSame(first, computer.compute(different))
        assertEquals(first, computer.compute(different))
    }
}

private const val BROWSE_SUFFIX = "query=|sort=TITLE|filters=formats=;libraries=;locations=;reading_statuses=;authors=;" +
    "series=;publishers=;genres=;tags=;languages=;places=;times=;moods="

private fun issue(source: SourceType): ReadableItem = ReadableItem(
    id = "${source.name}:item",
    sourceType = source,
    libraryId = "lib",
    title = "Issue",
    remoteFileType = "series",
    format = FormatType.CBZ,
)
