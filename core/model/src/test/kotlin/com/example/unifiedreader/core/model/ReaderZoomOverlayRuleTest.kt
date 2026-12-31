package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ReaderZoomOverlayRuleTest {
    @get:Rule val folder = TemporaryFolder()

    private val owner = "feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderZoomOverlay.kt"

    @Test
    fun `only the shared zoom overlay calculates both dock positions`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        assertTrue("Missing $owner", root.resolve(owner).isFile)
        val violations = scanViolations(root)
        assertTrue("Use ReaderZoomOverlay in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `reports the former comic and PDF calculations but allows other dock spacing`() {
        val main = folder.newFolder("feature", "reader-fixture", "src", "main")
        val pdf = "if (dockHeight != null) dockHeight + AppLayout.gridGap else (Reader.barHeight - Reader.pillHeight) / 2"
        main.resolve("Copy.kt").writeText(
            """
            val rise = if (dockVisible) dockHeight + AppLayout.gridGap
                else (LoopReaderDefaults.barHeight - LoopReaderDefaults.pillHeight) / 2
            val other = $pdf
            """.trimIndent(),
        )
        main.resolve("Allowed.kt").writeText(
            """
            ReaderZoomOverlay(visible, height, true, "rise") { ReaderZoomPill(label, window, reset) }
            val gap = if (shown) dockHeight + AppLayout.gridGap else Reader.dockInset
            val centre = (Reader.barHeight - Reader.pillHeight) / 2
            // $pdf
            val example = "$pdf"
            """.trimIndent(),
        )
        folder.root.resolve(owner).apply { parentFile.mkdirs() }.writeText(pdf)
        main.resolveSibling("test").apply { mkdir() }.resolve("Test.kt").writeText(pdf)
        assertEquals(
            listOf("feature/reader-fixture/src/main/Copy.kt:1", "feature/reader-fixture/src/main/Copy.kt:3"),
            scanViolations(folder.root),
        )
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val zoomRise = Regex(
        """\b\w+\s*\+\s*AppLayout\.gridGap\s+else\s*\(\s*(\w+)\.barHeight\s*-\s*\1\.pillHeight\s*\)\s*/\s*2\b""",
    )

    private fun scanViolations(root: File): List<String> =
        root.resolve("feature").listFiles().orEmpty().filter { it.name.startsWith("reader-") }
            .flatMap { it.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" && it != root.resolve(owner) }
            .flatMap { file ->
                val code = literalOrComment.replace(file.readText()) { token -> token.value.filter { it == '\n' } + " " }
                zoomRise.findAll(code).map { match ->
                    val line = code.take(match.range.first).count { it == '\n' } + 1
                    "${file.relativeTo(root).invariantSeparatorsPath}:$line"
                }
            }
}
