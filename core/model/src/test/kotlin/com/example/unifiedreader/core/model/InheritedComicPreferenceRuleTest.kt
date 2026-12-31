package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class InheritedComicPreferenceRuleTest {
    @get:Rule val folder = TemporaryFolder()

    private val owner = "java/com/example/unifiedreader/feature/reader/preferences/InheritedComicPreference.kt"

    @Test
    fun `only the shared comic preference resolves and reconciles series overrides`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val main = root.resolve("feature/reader-preferences/src/main")
        assertTrue("Missing $owner", main.resolve(owner).isFile)
        val violations = scanViolations(main)
        assertTrue("Use InheritedComicPreference in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `finds old and shared copies but allows calls comments and strings`() {
        val main = folder.newFolder("main")
        val copies = """
            item.comicSeriesPreferenceKey()
                ?.let(preferences.seriesModesByKey::get)
                ?: preferences.libraryModesById[item.libraryId]
            preferences.seriesDirectionsByKey - seriesOverrideUpdatesByKey.keys
            item.comicSeriesPreferenceKey()?.let(series::get) ?: libraryValue(item.libraryId)
            series - seriesUpdates.keys
        """.trimIndent()
        main.resolve("Copy.kt").writeText(copies)
        main.resolve(owner).apply { parentFile.mkdirs() }.writeText(copies)
        main.resolve("Caller.kt").writeText(
            """
            preferences.inheritance().resolve(item)
            val key = item.comicSeriesPreferenceKey() ?: return
            val label = item.comicSeriesPreferenceKey()?.let(labels::get) ?: "Unknown"
            // preferences.seriesModesByKey - seriesOverrideUpdatesByKey.keys
            val text = "series - seriesUpdates.keys"
            """.trimIndent(),
        )
        assertEquals(listOf("Copy.kt:1", "Copy.kt:4", "Copy.kt:5", "Copy.kt:6"), scanViolations(main))
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val duplicate = Regex(
        """\bcomicSeriesPreferenceKey\s*\(\s*\)\s*\?\.\s*let\s*\(\s*[\w.]+\s*::\s*get\s*\)\s*\?:""" +
            """\s*(?:preferences\.library(?:Modes|Directions)ById\s*\[|libraryValue\s*\()""" +
            """|\bseries\w*\s*-\s*series\w*Updates\w*\s*\.\s*keys\b""",
    )

    private fun scanViolations(main: File): List<String> = main.walkTopDown()
        .filter { it.isFile && it.extension == "kt" && it != main.resolve(owner) }
        .flatMap { file ->
            val code = literalOrComment.replace(file.readText()) { token -> token.value.filter { it == '\n' } + " " }
            duplicate.findAll(code).map { match ->
                val line = code.take(match.range.first).count { it == '\n' } + 1
                "${file.relativeTo(main).invariantSeparatorsPath}:$line"
            }
        }
        .sorted()
        .toList()
}
