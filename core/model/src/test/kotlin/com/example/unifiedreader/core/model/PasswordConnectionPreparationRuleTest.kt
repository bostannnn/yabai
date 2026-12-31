package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class PasswordConnectionPreparationRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `password sources use the shared preparation instead of adapting the inputs again`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = scanViolations(root)
        assertTrue("Use PasswordConnectionPreparation in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `reports direct calls and aliased imports only in password source production code`() {
        val kavita = folder.newFolder("source", "kavita", "src", "main", "java")
        val grimmory = folder.newFolder("source", "grimmory", "src", "main", "kotlin")
        kavita.resolve("Connect.kt").writeText(
            """
            import com.example.unifiedreader.prepareRemoteConnectInput as connect
            // prepareRemoteRefreshInput(form)
            val hint = "refreshedRemoteConnectionState"
            val ready = preparation.prepareConnect(form)
            """.trimIndent(),
        )
        grimmory.resolve("Refresh.kt").writeText(
            """
            /* prepareRemoteConnectInput(form) */
            val state = refreshedRemoteConnectionState(form)
            val request = com.example.unifiedreader.prepareRemoteRefreshInput(form)
            """.trimIndent(),
        )
        folder.newFolder("source", "bookorbit", "src", "main").resolve("Key.kt").writeText("prepareRemoteConnectInput(form)")
        folder.newFolder("source", "kavita", "src", "test").resolve("Test.kt").writeText("prepareRemoteRefreshInput(form)")

        assertEquals(
            listOf(
                "source/grimmory/src/main/kotlin/Refresh.kt:2",
                "source/grimmory/src/main/kotlin/Refresh.kt:3",
                "source/kavita/src/main/java/Connect.kt:1",
            ),
            scanViolations(folder.root),
        )
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val directHelper = Regex("""\b(?:prepareRemoteConnectInput|prepareRemoteRefreshInput|refreshedRemoteConnectionState)\b""")

    private fun scanViolations(root: File): List<String> = listOf("kavita", "grimmory")
        .flatMap { source -> root.resolve("source/$source/src/main").walkTopDown() }
        .filter { it.isFile && it.extension == "kt" }
        .flatMap { file ->
            val code = literalOrComment.replace(file.readText()) { token -> token.value.filter { it == '\n' } + " " }
            directHelper.findAll(code).map { match ->
                val line = code.take(match.range.first).count { it == '\n' } + 1
                "${file.relativeTo(root).invariantSeparatorsPath}:$line"
            }
        }
        .sorted()
}
