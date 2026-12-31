package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class LibraryVisibleProjectionRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `the library projects series order and expands downloading ids in one place each`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val main = root.resolve("feature/library/src/main")
        val library = "java/com/example/unifiedreader/feature/library"
        assertEquals(listOf("$library/LibraryVisibleProjection.kt"), occurrences(main, seriesOrder))
        assertEquals(listOf("$library/RemoteDownloadActionAvailability.kt"), occurrences(main, expansion))
    }

    @Test
    fun `finds both copies while ignoring unrelated sorts and calls to the shared helper`() {
        val main = folder.newFolder("main")
        main.resolve("Computer.kt").writeText(
            """
            buildVisibleLibraryItems(forceSeriesIssueOrder = input.isSeriesBrowseActive)
            buildVisibleLibraryItems(
                forceSeriesIssueOrder = state /* browse */ .isSeriesBrowseActive,
            )
            private fun buildActiveDownloadingItemIds(ids: Set<String>) = ids
            """.trimIndent(),
        )
        main.resolve("Other.kt").writeText(
            """
            buildVisibleLibraryItems(forceSeriesIssueOrder = true)
            buildActiveDownloadingItemIds(ids, index::itemById, index::trackedRemoteDownloadItemIds)
            // forceSeriesIssueOrder = input.isSeriesBrowseActive
            val text = "fun buildActiveDownloadingItemIds()"
            """.trimIndent(),
        )
        main.resolve("Window.kt").writeText("internal fun buildActiveDownloadingItemIds(ids: Set<String>) = ids")
        assertEquals(listOf("Computer.kt", "Computer.kt"), occurrences(main, seriesOrder))
        assertEquals(listOf("Computer.kt", "Window.kt"), occurrences(main, expansion))
    }

    // Both old passes wired this argument directly from the browse input. Other sorts are independent.
    private val seriesOrder = Regex("""\bforceSeriesIssueOrder\s*=\s*\w+\s*\.\s*isSeriesBrowseActive\b""")
    private val expansion = Regex("""\bfun\s+buildActiveDownloadingItemIds\s*\(""")
    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")

    private fun occurrences(main: File, pattern: Regex): List<String> = main.walkTopDown()
        .filter { it.isFile && it.extension == "kt" }
        .flatMap { file ->
            val code = literalOrComment.replace(file.readText(), " ")
            pattern.findAll(code).map { file.relativeTo(main).invariantSeparatorsPath }
        }
        .sorted()
        .toList()
}
