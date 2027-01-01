package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class PendingUploadRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun pendingUploadChecksBelongToSyncState() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = scanViolations(root)
        assertTrue("Use isPendingUpload or isPendingUploadState in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun reportsTheFormerBatchAndDiscardChecks() {
        val main = fixture()
        main.resolve("Queue.kt").writeText(
            """
            rows.filter { it.syncState == SyncState.DIRTY ||
                it.syncState == SyncState.FAILED }
            val pending = setOf(SyncState.FAILED.name, /* retry */ SyncState.DIRTY.name)
            """.trimIndent(),
        )
        assertEquals(listOf("app/src/main/Queue.kt:1", "app/src/main/Queue.kt:3"), scanViolations(folder.root))
    }

    @Test
    fun allowsSendingRulesDifferentRowsAndOtherStates() {
        val main = fixture()
        main.resolve("Sender.kt").writeText(
            """
            rows.filter { it.syncState.isPendingUpload }
            if (state == SyncState.DIRTY) send()
            if (old.state == SyncState.DIRTY || new.state == SyncState.FAILED) return
            val moving = setOf(SyncState.DIRTY, SyncState.FAILED, SyncState.SYNCING)
            // val waiting = this == SyncState.DIRTY || this == SyncState.FAILED
            val label = "setOf(SyncState.DIRTY, SyncState.FAILED)"
            """.trimIndent(),
        )
        assertTrue(scanViolations(folder.root).isEmpty())
    }

    private fun fixture(): File {
        folder.newFile("settings.gradle.kts").writeText("include(\":app\")")
        return folder.newFolder("app", "src", "main")
    }

    // SharedHelpersRuleTest's module discovery and literal stripping are private.
    private fun scanViolations(root: File): List<String> {
        val settings = root.resolve("settings.gradle.kts").readText().replace(Regex("""//[^\n]*|/\*[\s\S]*?\*/"""), "")
        val include = Regex("""(?m)^\s*include\s*\(([^)]*)\)""")
        val path = Regex("\"([^\"]+)\"")
        return include.findAll(settings)
            .flatMap { call -> path.findAll(call.groupValues[1]) }
            .map { match -> root.resolve(match.groupValues[1].removePrefix(":").replace(':', '/')) }
            .flatMap { module -> module.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" }
            .flatMap { file ->
                violationLines(file.readText()).map { line -> "${file.relativeTo(root).invariantSeparatorsPath}:$line" }
            }.toList()
    }

    private fun violationLines(source: String): List<Int> {
        if ("SyncState.DIRTY" !in source || "SyncState.FAILED" !in source) return emptyList()
        val code = literalOrComment.replace(source) { token -> token.value.filter { it == '\n' } + " " }
        return duplicate.findAll(code).map { code.take(it.range.first).count { char -> char == '\n' } + 1 }.toList()
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val duplicate = Regex(
        """(?m)(?:[({=]|\breturn)\h*(\w+(?:\.\w+)*)\s*==\s*SyncState\.(DIRTY|FAILED)\s*\|\|\s*""" +
            """\1\s*==\s*SyncState\.(?!\2)(?:DIRTY|FAILED)\h*(?=[)}]|$)|""" +
            """\bsetOf\s*\(\s*SyncState\.(DIRTY|FAILED)(\.name|)\s*,\s*SyncState\.(?!\3)(?:DIRTY|FAILED)\4\s*,?\s*\)""",
    )
}
