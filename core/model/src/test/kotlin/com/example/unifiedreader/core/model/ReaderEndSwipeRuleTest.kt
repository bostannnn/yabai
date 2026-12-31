package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ReaderEndSwipeRuleTest {
    @get:Rule val folder = TemporaryFolder()

    private val owner = "feature/reader-core/src/main/java/com/example/unifiedreader/feature/reader/core/ReaderEndSwipe.kt"

    @Test
    fun `only reader core calculates end swipe distance and dominance`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        assertTrue("Missing $owner", root.resolve(owner).isFile)
        val violations = scanViolations(root)
        assertTrue("Use ReaderEndSwipe.goesOn in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `reports both former calculations and ignores unrelated dimensions and zoom`() {
        val main = folder.newFolder("feature", "reader-fixture", "src", "main")
        main.resolve("Swipe.kt").writeText(
            """
            return along > minDistance && along >= abs(across) * EndSwipeDominanceRatio
            along > minDistance &&
                along >= abs(across) * DominanceRatio
            dx > limit && dx >= abs(dy) * 1.2f
            if (fontScale <= 1.2f) Modifier.heightIn(max = 48.dp) else Modifier
            if (abs(x) >= abs(y)) ReaderPanAxis.Horizontal else ReaderPanAxis.Vertical
            // along > minDistance && along >= abs(across) * DominanceRatio
            val text = "dx > limit && dx >= abs(dy) * 1.2f"
            """.trimIndent(),
        )
        val copy = "along > minDistancePx && along >= abs(across) * DominanceRatio"
        folder.root.resolve(owner).apply { parentFile.mkdirs() }.writeText(copy)
        main.resolveSibling("test").apply { mkdir() }.resolve("Test.kt").writeText(copy)
        assertEquals(
            listOf(1, 2, 4).map { "feature/reader-fixture/src/main/Swipe.kt:$it" },
            scanViolations(folder.root),
        )
    }

    private fun scanViolations(root: File): List<String> =
        root.resolve("feature").listFiles().orEmpty().filter { it.name.startsWith("reader-") }
            .flatMap { it.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" && it != root.resolve(owner) }
            .flatMap { file ->
                violationLines(file.readText()).map { line -> "${file.relativeTo(root).invariantSeparatorsPath}:$line" }
            }

    private fun violationLines(source: String): List<Int> {
        if (">=" !in source || "abs" !in source) return emptyList()
        val code = literalOrComment.replace(source) { token -> token.value.filter { it == '\n' } + " " }
        return calculation.findAll(code)
            .map { match -> code.take(match.range.first).count { it == '\n' } + 1 }
            .toList()
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val calculation = Regex(
        """\b(\w+)\s*>\s*\w+\s*&&\s*\1\s*>=\s*abs\s*\(\s*\w+\s*\)\s*\*\s*(?:\w*DominanceRatio|1\.2[fF])\b""",
    )
}
