package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ClockLabelRuleTest {
    @get:Rule val folder = TemporaryFolder()

    private val owner = "core/model/src/main/kotlin/com/example/unifiedreader/core/model/ClockLabel.kt"
    // Only non-display wire or log timestamps may be added here, with a reason for each repository path.
    private val wireAndLogFormats = emptyMap<String, String>()

    @Test
    fun onlyClockLabelBuildsClockPatterns() {
        val root = repositoryRoot()
        val files = productionKotlinFiles(root)
        assertTrue("ClockLabel.kt missing from scanned production sources", root.resolve(owner) in files)
        val violations = scanViolations(root, files)
        assertTrue("Use clockLabel for times of day:\n" + violations.joinToString("\n"), violations.isEmpty())
    }

    @Test
    fun reportsOnlyProductionClockPatternsWithFileAndLine() {
        folder.newFile("settings.gradle.kts").writeText(
            """
            include(":app")
            include(
                ":source:fixture",
                // ":source:ignored",
            )
            """.trimIndent(),
        )
        val main = folder.newFolder("source", "fixture", "src", "main", "kotlin")
        main.resolve("Labels.kt").writeText(
            """
            val date = SimpleDateFormat("d MMM", Locale.US)
            val clock = SimpleDateFormat("HH:mm", Locale.US)
            val time = DateTimeFormatter.ofPattern(
                "H:mm", Locale.US,
            )
            // SimpleDateFormat("hh:mm")
            val hint = "HH:mm"
            val dateOnly = DateTimeFormatter.ofPattern("d MMM yyyy")
            /* DateTimeFormatter.ofPattern("kk:mm") */
            val label = clockLabel(timestamp, zone)
            """.trimIndent(),
        )
        val app = folder.newFolder("app", "src", "main", "java")
        app.resolve("Other.kt").writeText("""val stamp = DateTimeFormatter.ofPattern("MMM d, hh:mm a")""")
        val test = folder.newFolder("app", "src", "test")
        test.resolve("Example.kt").writeText("""val time = SimpleDateFormat("HH:mm")""")
        assertEquals(
            listOf(
                "app/src/main/java/Other.kt:1",
                "source/fixture/src/main/kotlin/Labels.kt:2",
                "source/fixture/src/main/kotlin/Labels.kt:3",
            ),
            scanViolations(folder.root, productionKotlinFiles(folder.root)).sorted(),
        )
    }

    private fun scanViolations(root: File, files: List<File>): List<String> = files.flatMap { file ->
        val path = file.relativeTo(root).invariantSeparatorsPath
        if (path == owner || path in wireAndLogFormats) emptyList() else clockLines(file.readText()).map { "$path:$it" }
    }

    private val clockPattern = Regex("""[HhKk]{1,2}(?:[:. ]?mm|:m)""")
    private val formatterOrComment = Regex(
        """//[^\n]*|/\*[\s\S]*?\*/|"[^"\n]*"|""" +
            """\b(?:SimpleDateFormat|ofPattern|appendPattern|applyPattern|applyLocalizedPattern|DateFormat\s*\.\s*format)""" +
            """\s*\(\s*"+([^"\n]*)"+""",
    )

    private fun clockLines(source: String): List<Int> {
        if (!clockPattern.containsMatchIn(source)) return emptyList()
        return formatterOrComment.findAll(source)
            .filter { clockPattern.containsMatchIn(it.groupValues[1]) }
            .map { match -> source.substring(0, match.range.first).count { it == '\n' } + 1 }
            .toList()
    }

    // Same settings.gradle.kts discovery as SuspendRunCatchingRuleTest, including JVM and Android modules.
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

    private fun repositoryRoot(): File {
        var dir: File? = File(System.getProperty("user.dir")).absoluteFile
        while (dir != null && !dir.resolve("settings.gradle.kts").isFile) dir = dir.parentFile
        return requireNotNull(dir) { "settings.gradle.kts not found above ${System.getProperty("user.dir")}" }
    }
}
