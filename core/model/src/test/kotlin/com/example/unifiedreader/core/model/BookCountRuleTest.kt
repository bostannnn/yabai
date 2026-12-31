package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class BookCountRuleTest {
    @Test
    fun `production book counts use the model formatter`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val files = productionKotlinFiles(root)
        val owner = root.resolve("core/model/src/main/kotlin/com/example/unifiedreader/core/model/BookCountLabels.kt")
        assertTrue("Book count formatter missing from production sources", owner in files)
        val violations = files.filterNot { it == owner }.flatMap { file ->
            violationLines(file.readText()).map { line -> "${file.relativeTo(root).invariantSeparatorsPath}:$line" }
        }
        assertTrue("Use core.model.bookCountLabel in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `finds handwritten counts but ignores comments and unrelated book text`() {
        val source = """
            val noun = if (n == 1) "book" else "books"
            val total = "${'$'}n books"
            val one = "1 book"
            val button = "Show ${'$'}{appCount(n)} books"
            val joined = n.toString() + " books"
            val good = bookCountLabel(n)
            val empty = "No books yet"
            val key = "books"
            val label = "${'$'}{server.displayName()} books only"
            val shelf = "${'$'}name books only"
            // "2 books"
            /** "1 book" */
        """.trimIndent()
        assertEquals(listOf(1, 2, 3, 4, 5), violationLines(source))
    }

    // Follow SuspendRunCatchingRuleTest's private module discovery, including the source modules.
    private fun productionKotlinFiles(root: File): List<File> {
        val settings = root.resolve("settings.gradle.kts").readText()
            .replace(Regex("""//[^\n]*|/\*[\s\S]*?\*/"""), "")
        val include = Regex("""(?m)^\s*include\s*\(([^)]*)\)""")
        val path = Regex("\"([^\"]+)\"")
        return include.findAll(settings)
            .flatMap { call -> path.findAll(call.groupValues[1]) }
            .map { match -> root.resolve(match.groupValues[1].removePrefix(":").replace(':', '/')) }
            .flatMap { module -> module.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" }
            .toList()
    }

    private fun violationLines(source: String): List<Int> {
        if ("book" !in source) return emptyList()
        val code = stringOrComment.replace(source) { token ->
            if (token.value.startsWith('/')) token.value.filter { it == '\n' } else token.value
        }
        return handwritten.findAll(code)
            // A server name before "books" describes the source.
            .filterNot { it.value.startsWith("\$name ") || ".displayName()" in it.value }
            .map { match -> code.take(match.range.first).count { it == '\n' } + 1 }
            .distinct()
            .toList()
    }

    private val stringOrComment = Regex("""//[^\n]*|"[^"\n]*"|/\*[\s\S]*?\*/""")
    private val quantity = """(?:\b\d+|\$\w+|\$\{[^}\n]+\}|%,?[ds]|\+\s*")"""
    private val handwritten = Regex(
        """(?:"books?"\s*(?:\}\s*)?else\s*\{?|->)\s*"books?"|$quantity\h+books?\b""",
    )
}
