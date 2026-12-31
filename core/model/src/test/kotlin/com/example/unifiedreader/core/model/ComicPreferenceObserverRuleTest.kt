package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ComicPreferenceObserverRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only the shared observer waits for hydration and reconciles comic preferences`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val owner = "feature/reader-preferences/src/main/java/com/example/unifiedreader/" +
            "feature/reader/preferences/ComicPreferenceObserver.kt"
        assertEquals(listOf(owner), observers(root))
    }

    @Test
    fun `detects both old controllers and a copied observer but allows callers and unrelated hydration`() {
        val app = folder.newFolder("app", "src", "main")
        val preferences = folder.newFolder("feature", "reader-preferences", "src", "main")
        val wait = "preferencesStore.isHydratedFlow.first { it }"
        app.resolve("Mode.kt").writeText("$wait\nbuildComicReaderModeReconciliationPlan(p, items, overrides)")
        app.resolve("Direction.kt").writeText("$wait\nbuildComicReadingDirectionReconciliationPlan(p, items, overrides)")
        preferences.resolve("Copy.kt").writeText("$wait\ninheritance(p).reconcile(items, overrides, ::Pair)")
        preferences.resolve("Plan.kt").writeText("preferences.inheritance().reconcile(items, overrides, ::Plan)")
        app.resolve("Caller.kt").writeText(
            """
            ComicPreferenceObserver.readerMode(scope, store).observe()
            sessions.isHydratedFlow.first { it }
            // buildComicReaderModeReconciliationPlan(p, items, overrides)
            val text = "inheritance(p).reconcile(items, overrides, ::Pair)"
            """.trimIndent(),
        )
        assertEquals(
            listOf("app/src/main/Direction.kt", "app/src/main/Mode.kt", "feature/reader-preferences/src/main/Copy.kt"),
            observers(folder.root),
        )
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val hydration = Regex("""\bisHydratedFlow\s*\.\s*first\b""")
    private val reconciliation = Regex(
        """\bbuildComic(?:ReaderMode|ReadingDirection)ReconciliationPlan\s*\(|\binheritance\s*\([^)]*\)\s*\.\s*reconcile\s*\(""",
    )

    private fun observers(root: File): List<String> = listOf("app", "feature/reader-preferences")
        .flatMap { root.resolve("$it/src/main").walkTopDown() }
        .filter { it.isFile && it.extension == "kt" }
        .filter { file ->
            val source = file.readText()
            if ("isHydratedFlow" !in source) return@filter false
            val code = literalOrComment.replace(source, " ")
            hydration.containsMatchIn(code) && reconciliation.containsMatchIn(code)
        }
        .map { it.relativeTo(root).invariantSeparatorsPath }
        .sorted()
}
