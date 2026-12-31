package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SharedHelpersRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only core common declares the shared collection helpers`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = scanViolations(root)
        assertTrue(
            "Use IdentityBox and mapNotNullValues from core:common in:\n" + violations.joinToString("\n"),
            violations.isEmpty(),
        )
    }

    @Test
    fun `reports only duplicate declarations in included production sources`() {
        folder.newFile("settings.gradle.kts").writeText(
            """
            include(":core:common")
            include(
                ":app",
                ":source:fixture",
                // ":source:ignored",
            )
            """.trimIndent(),
        )
        val app = folder.newFolder("app", "src", "main", "java")
        app.resolve("Keys.kt").writeText(
            """
            val key = IdentityBox(items)
            // class IdentityBox
            internal class IdentityBox<T>(val value: T)
            fun IdentityBox<*>.asKey() = this
            """.trimIndent(),
        )
        val source = folder.newFolder("source", "fixture", "src", "main", "kotlin")
        source.resolve("Maps.kt").writeText(
            """
            val values = pages.mapNotNullValues { _, page -> page }
            val text = "fun mapNotNullValues()"
            /* private class IdentityBox */
            private inline fun <K, V, R : Any> Map<K, V>.mapNotNullValues(
                transform: (K, V) -> R?,
            ): Map<K, R> = emptyMap()
            """.trimIndent(),
        )
        val owner = folder.newFolder("core", "common", "src", "main", "kotlin")
        owner.resolve("IdentityBox.kt").writeText("class IdentityBox")
        val test = folder.newFolder("app", "src", "test")
        test.resolve("Fixture.kt").writeText("class IdentityBox")
        val ignored = folder.newFolder("source", "ignored", "src", "main")
        ignored.resolve("Ignored.kt").writeText("fun mapNotNullValues() = Unit")
        assertEquals(
            listOf("app/src/main/java/Keys.kt:3", "source/fixture/src/main/kotlin/Maps.kt:4"),
            scanViolations(folder.root).sorted(),
        )
    }

    private fun scanViolations(root: File): List<String> =
        includedModules(root).filterNot { it == root.resolve("core/common") }
            .flatMap { module -> module.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" }
            .flatMap { file ->
                declarationLines(file.readText()).map { line -> "${file.relativeTo(root).invariantSeparatorsPath}:$line" }
            }

    // Same settings.gradle.kts discovery as SuspendRunCatchingRuleTest, whose helpers are private.
    private fun includedModules(root: File): List<File> {
        val settings = root.resolve("settings.gradle.kts").readText()
            .replace(Regex("""//[^\n]*|/\*[\s\S]*?\*/"""), "")
        val include = Regex("""(?m)^\s*include\s*\(([^)]*)\)""")
        val path = Regex("\"([^\"]+)\"")
        return include.findAll(settings)
            .flatMap { call -> path.findAll(call.groupValues[1]) }
            .map { match -> root.resolve(match.groupValues[1].removePrefix(":").replace(':', '/')) }
            .toList()
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val helperName = """`?(?:IdentityBox|mapNotNullValues)\b`?"""
    private val declaration = Regex(
        """\b(?:class|interface|object|typealias|val|var)\s+$helperName|\bfun\s+[^(){}=;]*?\b$helperName\s*\(""",
    )

    private fun declarationLines(source: String): List<Int> {
        if ("IdentityBox" !in source && "mapNotNullValues" !in source) return emptyList()
        val code = literalOrComment.replace(source) { token -> token.value.filter { it == '\n' } + " " }
        return declaration.findAll(code)
            .map { match -> code.take(match.range.first).count { it == '\n' } + 1 }
            .toList()
    }
}
