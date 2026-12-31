package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ComicPreferenceStoreRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun `only ComicPreferenceStoreSupport builds and reads prefixed comic keys`() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val main = root.resolve("feature/reader-preferences/src/main")
        val owner = "java/com/example/unifiedreader/feature/reader/preferences/ComicPreferenceStoreSupport.kt"
        assertEquals(listOf(owner), filesUsing(main, writeKey))
        assertEquals(listOf(owner), filesUsing(main, readKey))
    }

    @Test
    fun `finds the former key builders and decoders but allows codec declarations and ordinary preferences`() {
        val main = folder.newFolder("main")
        main.resolve("Write.kt").writeText("stringPreferencesKey(LIBRARY_MODE_PREFIX + encodeComicPreferenceId(id))")
        main.resolve("Read.kt").writeText("decodeComicPreferenceId(key.name.removePrefix(SERIES_DIRECTION_PREFIX))")
        main.resolve("Other.kt").writeText(
            """
            fun encodeComicPreferenceId(id: String) = id
            fun decodeComicPreferenceId(id: String) = id
            val key = stringPreferencesKey(prefix + id)
            support.setSeriesOverride(id, mode)
            // prefix + encodeComicPreferenceId(id)
            val text = "decodeComicPreferenceId(name.removePrefix(prefix))"
            """.trimIndent(),
        )
        assertEquals(listOf("Write.kt"), filesUsing(main, writeKey))
        assertEquals(listOf("Read.kt"), filesUsing(main, readKey))
    }

    private val writeKey = Regex("""\+\s*encodeComicPreferenceId\s*\(""")
    private val readKey = Regex("""\bdecodeComicPreferenceId\s*\(\s*[\w.]+\s*\.\s*removePrefix\s*\(""")
    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'""")

    private fun filesUsing(main: File, pattern: Regex): List<String> = main.walkTopDown()
        .filter { it.isFile && it.extension == "kt" }
        .filter { pattern.containsMatchIn(literalOrComment.replace(it.readText(), " ")) }
        .map { it.relativeTo(main).invariantSeparatorsPath }
        .sorted()
        .toList()
}
