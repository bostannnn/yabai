package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class SharedServerFakesRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only the shared source fixtures declare the server fakes`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = scanViolations(root)
        assertTrue("Use the source sharedTest fakes in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `finds copied fakes but allows their owners calls comments and strings`() {
        val app = folder.newFolder("app", "src", "sharedTest")
        app.resolve("Copies.kt").writeText(
            """
            val fake = FakeKavitaCatalogSyncer()
            // class FakeGrimmoryCredentialStore
            private class FakeKavitaCatalogSyncer
            val example = "class FakeKavitaCredentialStore"
            class FakeGrimmoryCredentialStore
            """.trimIndent(),
        )
        val test = folder.newFolder("source", "grimmory", "src", "test")
        test.resolve("Copy.kt").writeText("internal class FakeGrimmoryCatalogSyncer")
        val owner = folder.root.resolve(ownerPath("Kavita"))
        owner.parentFile.mkdirs()
        owner.writeText("class FakeKavitaCatalogSyncer\nclass FakeKavitaCredentialStore")
        assertEquals(
            listOf("app/src/sharedTest/Copies.kt:3", "app/src/sharedTest/Copies.kt:5", "source/grimmory/src/test/Copy.kt:1"),
            scanViolations(folder.root),
        )
    }

    private fun ownerPath(server: String) =
        "source/${server.lowercase()}/src/sharedTest/java/com/example/unifiedreader/${server}TestSupport.kt"

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val declaration = Regex("""\bclass\s+Fake(Kavita|Grimmory)(?:CatalogSyncer|CredentialStore)\b""")

    private fun scanViolations(root: File): List<String> =
        listOf("app", "source/kavita", "source/grimmory").flatMap { module ->
            listOf("test", "sharedTest", "androidTest").flatMap { set -> root.resolve("$module/src/$set").walkTopDown() }
        }.filter { it.isFile && it.extension == "kt" }.flatMap { file ->
            val path = file.relativeTo(root).invariantSeparatorsPath
            val source = file.readText()
            if (!declaration.containsMatchIn(source)) return@flatMap emptySequence<String>()
            val code = literalOrComment.replace(source) { token -> token.value.filter { it == '\n' } + " " }
            declaration.findAll(code).filterNot { ownerPath(it.groupValues[1]) == path }.map { match ->
                val line = code.take(match.range.first).count { it == '\n' } + 1
                "$path:$line"
            }
        }.sorted()
}
