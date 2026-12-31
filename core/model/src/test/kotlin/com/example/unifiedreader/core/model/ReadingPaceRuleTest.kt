package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ReadingPaceRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only the pace accumulator estimates time left with both thresholds`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        assertEquals(
            "Use ReadingPaceAccumulator for session-based time left",
            listOf("core/model/src/main/kotlin/com/example/unifiedreader/journal/ReadingPaceAccumulator.kt"),
            thresholdFiles(root),
        )
    }

    @Test
    fun `finds copied estimates but allows unrelated Journal thresholds and examples`() {
        folder.newFile("settings.gradle.kts").writeText(
            """
            include(":app")
            include(
                ":source:fixture",
                // ":source:ignored",
            )
            """.trimIndent(),
        )
        val copy = """
            private const val MinPaceMillis = 5 * 60_000L
            private const val MinPaceShare = 0.02
            fun timeLeft() = (millis * left / share).roundToLong()
        """.trimIndent()
        val app = folder.newFolder("app", "src", "main", "java")
        app.resolve("Copy.kt").writeText(copy)
        app.resolve("Journal.kt").writeText(
            """
            private const val JournalOpenedOnlyMillis = 5 * 60_000L
            private const val MIN_CONTINUED_PERCENT_DELTA = 0.02
            // return (millis * left / share).roundToLong()
            """.trimIndent(),
        )
        app.resolve("Timeout.kt").writeText("val timeout = 300_000L // val share = 0.02")
        app.resolve("Event.kt").writeText(
            """
            val delta = 0.02
            val text = "val duration = 300000L"
            /* val duration = 5 * 60_000L */
            """.trimIndent(),
        )
        val source = folder.newFolder("source", "fixture", "src", "main", "kotlin")
        source.resolve("Renamed.kt").writeText(
            "val share: Double = 0.02\nval duration = 300_000L\nfun estimate() = (elapsed * remaining / progress).roundToLong()",
        )
        folder.newFolder("app", "src", "test").resolve("Example.kt").writeText(copy)
        folder.newFolder("source", "ignored", "src", "main").resolve("Other.kt").writeText(copy)
        assertEquals(
            listOf("app/src/main/java/Copy.kt", "source/fixture/src/main/kotlin/Renamed.kt"),
            thresholdFiles(folder.root),
        )
    }

    // Follow SharedHelpersRuleTest's private module discovery for both JVM and Android sources.
    private fun thresholdFiles(root: File): List<String> {
        val settings = root.resolve("settings.gradle.kts").readText()
            .replace(Regex("""//[^\n]*|/\*[\s\S]*?\*/"""), "")
        val include = Regex("""(?m)^\s*include\s*\(([^)]*)\)""")
        val path = Regex("\"([^\"]+)\"")
        return include.findAll(settings)
            .flatMap { call -> path.findAll(call.groupValues[1]) }
            .map { match -> root.resolve(match.groupValues[1].removePrefix(":").replace(':', '/')) }
            .flatMap { module -> module.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" && hasPaceEstimate(it.readText()) }
            .map { it.relativeTo(root).invariantSeparatorsPath }
            .sorted()
            .toList()
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val declaration = """\bval\s+\w+\s*(?::\s*\w+\s*)?=\s*"""
    private val fiveMinutes = Regex("""$declaration(?:5\s*\*\s*60_?000|300_?000)L?\b""")
    private val twoPercent = Regex("""${declaration}0\.02[fF]?\b""")

    private val timeLeft = Regex("""\(\s*\w+\s*\*\s*(?:left|remaining)\s*/\s*\w+\s*\)\s*\.\s*roundToLong\s*\(""")

    private fun hasPaceEstimate(source: String): Boolean {
        if ("0.02" !in source) return false
        val code = literalOrComment.replace(source, " ")
        return fiveMinutes.containsMatchIn(code) && twoPercent.containsMatchIn(code) && timeLeft.containsMatchIn(code)
    }
}
