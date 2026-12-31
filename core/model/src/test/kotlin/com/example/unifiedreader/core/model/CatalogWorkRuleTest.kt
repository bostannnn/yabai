package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class CatalogWorkRuleTest {
    @get:Rule val folder = TemporaryFolder()

    private val owner = "source/core/src/main/java/com/example/unifiedreader/CatalogWork.kt"

    @Test
    fun `only CatalogWork relays queued catalog progress`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        assertTrue("Missing $owner", root.resolve(owner).isFile)
        val violations = scanViolations(root)
        assertTrue("Use CatalogWork.runCatalogWorkWithProgress in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `reports the former bridges but allows unrelated channels and shared calls`() {
        val main = folder.newFolder("source", "fixture", "src", "main")
        val copy = """
            val steps = Channel<KavitaSyncProgress>(Channel.UNLIMITED)
            launch { for (step in steps) onProgress(step) }
        """.trimIndent()
        main.resolve("Sync.kt").writeText(
            """
            runCatalogWorkWithProgress(dispatcher, onProgress) { sync(it) }
            val jobs = Channel<Job>(Channel.UNLIMITED)
            launch { for (job in jobs) job.join() }
            val steps = Channel<GrimmorySyncProgress>(Channel.UNLIMITED)
            launch { for (step in steps) onProgress(step) }
            """.trimIndent(),
        )
        main.resolve("Other.kt").writeText("$copy\n/* $copy */")
        main.resolve("Download.kt").writeText(
            """
            val bytes = Channel<Long>(Channel.UNLIMITED)
            launch { for (count in bytes) onProgress(count) }
            """.trimIndent(),
        )
        folder.root.resolve(owner).apply { parentFile.mkdirs() }.writeText(copy)
        main.resolveSibling("test").apply { mkdir() }.resolve("Test.kt").writeText(copy)
        assertEquals(
            listOf("source/fixture/src/main/Other.kt:1", "source/fixture/src/main/Sync.kt:4"),
            scanViolations(folder.root).sorted(),
        )
    }

    private fun scanViolations(root: File): List<String> =
        root.resolve("source").listFiles().orEmpty()
            .flatMap { it.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" && it != root.resolve(owner) }
            .flatMap { file ->
                violationLines(file.readText()).map { line -> "${file.relativeTo(root).invariantSeparatorsPath}:$line" }
            }

    private fun violationLines(source: String): List<Int> {
        if ("Channel.UNLIMITED" !in source) return emptyList()
        val code = literalOrComment.replace(source) { token -> token.value.filter { it == '\n' } + " " }
        return bridge.findAll(code)
            .map { match -> code.take(match.range.first).count { it == '\n' } + 1 }
            .toList()
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val bridge = Regex(
        """\bval\s+(\w+)\s*=\s*Channel\s*<\s*(?:Kavita|Grimmory|Source)SyncProgress\s*>\s*\(\s*Channel\.UNLIMITED\s*\)\s*""" +
            """launch\s*\{\s*for\s*\(\s*(\w+)\s+in\s+\1\s*\)\s*\{?\s*onProgress\s*\(\s*\2\s*\)""",
    )
}
