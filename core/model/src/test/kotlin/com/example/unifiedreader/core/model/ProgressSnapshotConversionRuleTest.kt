package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ProgressSnapshotConversionRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only the reader session adapter maps reader snapshots to sync snapshots`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val owner = "java/com/example/unifiedreader/ReaderSessionProgressStoreAdapter.kt"
        assertEquals(listOf(owner), conversions(root.resolve("source/core/src/main")))
    }

    @Test
    fun `finds an inline copy but allows delegation and unrelated constructors`() {
        val main = folder.newFolder("main")
        main.resolve("Copy.kt").writeText(
            """
            fun ReaderProgressSnapshot.compare() = decide(
                local = ProgressSyncSnapshot(
                    itemId = itemId,
                    locatorType = locatorType,
                    isExplicitUnreadReset = isExplicitUnreadReset,
                ),
            )
            """.trimIndent(),
        )
        main.resolve("Allowed.kt").writeText(
            """
            fun ReaderProgressSnapshot.compare() = toProgressSyncSnapshot(setAsideAtSave = null)
            // ProgressSyncSnapshot(locatorType = locatorType, isExplicitUnreadReset = isExplicitUnreadReset)
            val example = "ProgressSyncSnapshot(locatorType = locatorType, isExplicitUnreadReset = isExplicitUnreadReset)"
            fun Other.toSync() = ProgressSyncSnapshot(locatorType = locatorType, isExplicitUnreadReset = isExplicitUnreadReset)
            """.trimIndent(),
        )
        assertEquals(listOf("Copy.kt"), conversions(main))
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val functionStart = Regex("""\bfun\s+""")
    private val syncConstructor = Regex("""\bProgressSyncSnapshot\s*\([^()]*\)""")
    private val locator = Regex("""\blocatorType\s*=\s*locatorType\b""")
    private val reset = Regex("""\bisExplicitUnreadReset\s*=\s*isExplicitUnreadReset\b""")

    private fun conversions(main: File): List<String> = main.walkTopDown()
        .filter { it.isFile && it.extension == "kt" }
        .flatMap { file ->
            val code = literalOrComment.replace(file.readText(), " ")
            functionStart.splitToSequence(code)
                .filter { it.startsWith("ReaderProgressSnapshot.") }
                .flatMap { syncConstructor.findAll(it) }
                .filter { locator.containsMatchIn(it.value) && reset.containsMatchIn(it.value) }
                .map { file.relativeTo(main).invariantSeparatorsPath }
        }
        .toList()
}
