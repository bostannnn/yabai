package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryReadingStatus
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Test

class LibraryProgressTest {
    @Test
    fun activeIssueWinsThenHoldThenDroppedEvenBesideFinishedAndUntouchedIssues() {
        val place = ItemProgressSummary("", 0.45f)
        val held = place.copy(setAside = LibraryReadingStatus.ON_HOLD)
        val dropped = place.copy(setAside = LibraryReadingStatus.DROPPED)
        val mixed = listOf(null, place.copy(isFinished = true), dropped)
        assertEquals(LibraryReadingStatus.DROPPED, seriesReadingStatus(mixed))
        assertEquals(LibraryReadingStatus.ON_HOLD, seriesReadingStatus(mixed + held))
        assertEquals(LibraryReadingStatus.IN_PROGRESS, seriesReadingStatus(mixed + held + place))
    }

    @Test
    fun `percentages round as the readers do`() {
        // Page 78 of 202 is 38.6%: the comic reader says 39%, so the card does too.
        assertEquals("39%", ItemProgressSummary(label = "", fraction = 78f / 202f).percentLabel)
        assertEquals("0%", ItemProgressSummary(label = "", fraction = 0f).percentLabel)
        assertEquals("100%", ItemProgressSummary(label = "", fraction = 1f).percentLabel)
    }

    @Test
    fun `a book that was only opened is not in progress`() {
        val status = ProgressSamples.mapValues { (_, progress) -> progress.readingStatus() }

        assertEquals(LibraryReadingStatus.NOT_STARTED, status["never opened"])
        assertEquals(LibraryReadingStatus.NOT_STARTED, status["opened, under one percent"])
        assertEquals(LibraryReadingStatus.NOT_STARTED, status["first page of eight"])
        assertEquals(LibraryReadingStatus.IN_PROGRESS, status["one percent"])
        assertEquals(LibraryReadingStatus.IN_PROGRESS, status["second page of eight"])
        assertEquals(LibraryReadingStatus.FINISHED, status["read to the last screen"])
        assertEquals(LibraryReadingStatus.FINISHED, status["the only page"])
        assertEquals(LibraryReadingStatus.FINISHED, status["marked read, opened again"])
    }

    @Test
    fun `a series is in progress from its first read issue to its last`() {
        val read = ProgressSamples["read to the last screen"]
        val opened = ProgressSamples["first page of eight"]
        val halfway = ProgressSamples["second page of eight"]

        assertEquals(LibraryReadingStatus.NOT_STARTED, seriesReadingStatus(listOf(null, opened)))
        assertEquals(LibraryReadingStatus.IN_PROGRESS, seriesReadingStatus(listOf(read, null)))
        assertEquals(LibraryReadingStatus.IN_PROGRESS, seriesReadingStatus(listOf(halfway, null)))
        assertEquals(LibraryReadingStatus.FINISHED, seriesReadingStatus(listOf(read, read)))
    }

    /** Opt-in, like `core:model`'s `IosFixtureWriterTest`: the rule above as data, for the Swift port to check. */
    @Test
    fun `write the reading status fixture`() {
        val path = System.getenv("YABAI_IOS_FIXTURES_DIR")
        assumeTrue("Set YABAI_IOS_FIXTURES_DIR to write the fixture", !path.isNullOrBlank())
        val single = ProgressSamples.map { (name, progress) ->
            """{"name": "$name", "input": {"progress": ${progress.json()}}, "output": "${progress.readingStatus()}"}"""
        }
        val samples = ProgressSamples.toList()
        val series = samples.flatMap { (first, one) ->
            samples.map { (second, other) ->
                """{"name": "$first + $second", "input": {"issues": [${one.json()}, ${other.json()}]}, """ +
                    """"output": "${seriesReadingStatus(listOf(one, other))}"}"""
            }
        }
        val functions = mapOf("ItemProgressSummary.readingStatus" to single, "seriesReadingStatus" to series)
            .map { (name, cases) -> "    \"$name\": [\n      ${cases.joinToString(",\n      ")}\n    ]" }
        File(path, "LibraryReadingStatus.json")
            .writeText("{\n  \"functions\": {\n${functions.joinToString(",\n")}\n  }\n}\n")
    }

    private fun ItemProgressSummary?.json(): String = this?.let {
        """{"fraction": $fraction, "currentPage": $currentPage, "pageCount": $pageCount, "isFinished": $isFinished}"""
    } ?: "null"
}

private val ProgressSamples: Map<String, ItemProgressSummary?> = mapOf(
    "never opened" to null,
    "opened, no place kept" to ItemProgressSummary(label = "", fraction = 0f),
    "opened, under one percent" to ItemProgressSummary(label = "", fraction = 0.006f),
    "one percent" to ItemProgressSummary(label = "", fraction = 0.01f),
    "first page of eight" to ItemProgressSummary(label = "", fraction = 0.125f, currentPage = 1, pageCount = 8),
    "second page of eight" to ItemProgressSummary(label = "", fraction = 0.25f, currentPage = 2, pageCount = 8),
    "almost read" to ItemProgressSummary(label = "", fraction = 0.99f, currentPage = 99, pageCount = 100),
    "read to the last screen" to ItemProgressSummary(label = "", fraction = 0.9995f),
    "the only page" to ItemProgressSummary(label = "", fraction = 1f, currentPage = 1, pageCount = 1),
    "marked read, opened again" to
        ItemProgressSummary(label = "", fraction = 0.125f, currentPage = 1, pageCount = 8, isFinished = true),
)
