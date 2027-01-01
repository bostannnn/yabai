package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class ComicPreviewJobsRuleTest {
    private val owner = "feature/reader-comics/src/main/java/com/example/unifiedreader/ComicPreviewJobs.kt"

    @Test
    fun onlyComicPreviewJobsLaunchesThePreviewWorkerLoop() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val violations = listOf("app", "feature/reader-comics")
            .flatMap { module -> root.resolve("$module/src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" && it != root.resolve(owner) }
            .filter { launchesPreviewWorkers(it.readText()) }
            .map { it.relativeTo(root).invariantSeparatorsPath }
        assertTrue("Use ComicPreviewJobs in:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun detectsTheCopiedLoopRegardlessOfWindowName() {
        val copy = """
            repeat(minOf(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY, pendingIndexes.size)) {
                launch { warm() }
            }
        """.trimIndent()
        assertTrue(launchesPreviewWorkers(copy))
        assertTrue(launchesPreviewWorkers(copy.replace("pendingIndexes", "pendingPages")))
    }

    @Test
    fun permitsDelegationSemaphoreSizingAndOtherWorkers() {
        val caller = """
            previewJobs.retargetEntries(window, entries) { warm(it) }
            val limit = Semaphore(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY)
            repeat(minOf(ComicPageLoaderCacheSizing.PREFETCH_LOAD_CONCURRENCY, pages.size)) { launch { load() } }
            // repeat(minOf(ComicPageLoaderCacheSizing.PREVIEW_LOAD_CONCURRENCY, pages.size)) { launch { } }
        """.trimIndent()
        assertFalse(launchesPreviewWorkers(caller))
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val workerLoop = Regex(
        """\brepeat\s*\(\s*minOf\s*\(\s*ComicPageLoaderCacheSizing\.PREVIEW_LOAD_CONCURRENCY\s*,""" +
            """\s*\w+\.size\s*\)\s*\)\s*\{\s*launch\s*\{""",
    )

    private fun launchesPreviewWorkers(source: String): Boolean =
        "PREVIEW_LOAD_CONCURRENCY" in source && workerLoop.containsMatchIn(literalOrComment.replace(source, " "))
}
