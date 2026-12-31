package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ListMembershipActionsRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `app delegates membership writes and series mirroring to Lists`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = scanViolations(root)
        assertTrue("Use ListMembershipActions in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `flags direct writes and series calculations but allows delegation and unrelated edits`() {
        val main = folder.newFolder("app", "src", "main", "java")
        main.resolve("Copy.kt").writeText(
            """
            server.setInShelf(list.id, items, inList)
            server?.removeFromShelf /* editor */ (draft.listId, removed)
            val ids = wantToReadSeriesChange(changed, added, remaining, mirror::seriesIdOf)
            """.trimIndent(),
        )
        main.resolve("Delegate.kt").writeText(
            """
            membership.setInList(list, items, inList)
            membership.applyDraft(draft)
            store.removeItems(id, items)
            // server.setInShelf(id, items, true)
            val text = "wantToReadSeriesChange()"
            """.trimIndent(),
        )
        folder.newFolder("app", "src", "test").resolve("Shelf.kt").writeText("store.removeFromShelf(id, items)")
        assertEquals(listOf("java/Copy.kt:1", "java/Copy.kt:2", "java/Copy.kt:3"), scanViolations(folder.root))
    }

    private val directCall = Regex("""(?:\bwantToReadSeriesChange|\.\s*(?:setInShelf|removeFromShelf))\s*\(""")
    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")

    private fun scanViolations(root: File): List<String> {
        val main = root.resolve("app/src/main")
        return main.walkTopDown().filter { it.isFile && it.extension == "kt" }.flatMap { file ->
            val code = literalOrComment.replace(file.readText()) { token -> token.value.filter { it == '\n' } + " " }
            directCall.findAll(code).map { match ->
                val line = code.take(match.range.first).count { it == '\n' } + 1
                "${file.relativeTo(main).invariantSeparatorsPath}:$line"
            }
        }.sorted().toList()
    }
}
