package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class DownloadStatusPolicyRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `download scheduling uses the shared status set`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val main = root.resolve("feature/downloads/src/main")
        val owner = main.resolve("java/com/example/unifiedreader/feature/downloads/DownloadStatusPolicy.kt")
        assertTrue("Missing $owner", owner.isFile)
        val violations = scanViolations(main, owner)
        assertTrue("Use SchedulableDownloadStatuses in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun `reports reordered scheduling sets but allows waiting pausing and cancellation`() {
        val main = folder.newFolder("main")
        val owner = main.resolve("DownloadStatusPolicy.kt")
        owner.writeText("val statuses = WaitingDownloadStatuses + DownloadEntryStatus.Running")
        main.resolve("Worker.kt").writeText(
            """
            val allowed = SchedulableDownloadStatuses
            val duplicate = setOf(
                DownloadEntryStatus.Running, /* paused too */ DownloadEntryStatus.PausedConnectivity,
                DownloadEntryStatus.Queued,
            )
            val waiting = setOf(DownloadEntryStatus.Queued, DownloadEntryStatus.PausedConnectivity)
            val pause = setOf(DownloadEntryStatus.Queued, DownloadEntryStatus.Running)
            val cancel = setOf(DownloadEntryStatus.Queued, DownloadEntryStatus.PausedConnectivity,
                DownloadEntryStatus.Running, DownloadEntryStatus.Canceling)
            // WaitingDownloadStatuses + DownloadEntryStatus.Running
            val label = "WaitingDownloadStatuses + DownloadEntryStatus.Running"
            val rebuilt = WaitingDownloadStatuses + DownloadEntryStatus.Running
            """.trimIndent(),
        )
        assertEquals(listOf("Worker.kt:2", "Worker.kt:12"), scanViolations(main, owner))
    }

    private fun scanViolations(main: File, owner: File): List<String> = main.walkTopDown()
        .filter { it.isFile && it.extension == "kt" && it != owner }
        .flatMap { file ->
            val code = literalOrComment.replace(file.readText()) { token -> token.value.filter { it == '\n' } + " " }
            candidate.findAll(code).filter { match ->
                val items = match.groups[1]?.value
                items == null || items.split(',').map { it.trim() }.filter { it.isNotEmpty() }.toSet() == scheduling
            }.map { match ->
                val line = code.take(match.range.first).count { it == '\n' } + 1
                "${file.relativeTo(main).invariantSeparatorsPath}:$line"
            }
        }.toList()

    private val scheduling = setOf("DownloadEntryStatus.Queued", "DownloadEntryStatus.PausedConnectivity", "DownloadEntryStatus.Running")
    private val candidate = Regex("""\bsetOf\s*\(([^()]*)\)|\bWaitingDownloadStatuses\s*\+\s*DownloadEntryStatus\.Running\b""")
    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
}
