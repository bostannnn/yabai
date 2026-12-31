package com.example.unifiedreader.core.model

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class CoverPaletteSamplerRuleTest {
    @get:Rule val folder = TemporaryFolder()

    @Test
    fun onlyTheCoverSamplerTurnsPixelsIntoCoverSwatches() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val owner = "feature/library-covers/src/main/java/com/example/unifiedreader/feature/library/CoverPaletteSampler.kt"
        assertEquals(listOf(owner), samplers(root))
    }

    @Test
    fun detectsARenamedCopyButAllowsGeneratedJacketsAndUnrelatedPixelHelpers() {
        val main = folder.newFolder("feature", "library", "src", "main")
        main.resolve("Copy.kt").writeText(
            """
            private fun sample(
                pixels: IntArray,
            ): AppCoverSwatches? = null
            """.trimIndent(),
        )
        main.resolve("Allowed.kt").writeText(
            """
            fun generatedJacketSwatches(item: ReadableItem): AppCoverSwatches = jacket(item)
            fun average(pixels: IntArray): Int = pixels.first()
            val palette = rememberCoverPalette(book)
            // fun sample(pixels: IntArray): AppCoverSwatches? = null
            val example = "fun sample(pixels: IntArray): AppCoverSwatches?"
            """.trimIndent(),
        )
        main.resolveSibling("test").apply { mkdir() }.resolve("Test.kt").writeText(main.resolve("Copy.kt").readText())
        assertEquals(listOf("feature/library/src/main/Copy.kt"), samplers(folder.root))
    }

    private val literalOrComment = Regex("""//[^\n]*|/\*[\s\S]*?\*/|"{3}[\s\S]*?"{3}|"(?:\\.|[^"\\\n])*"|'(?:\\.|.)'""")
    private val sampler = Regex("""\bfun\s+\w+\s*\(\s*\w+\s*:\s*IntArray\s*,?\s*\)\s*:\s*AppCoverSwatches\b""")

    private fun samplers(root: File): List<String> {
        val modules = listOf("feature", "core", "source", "data").flatMap { root.resolve(it).listFiles().orEmpty().toList() }
        return (modules + root.resolve("app")).flatMap { it.resolve("src/main").walkTopDown() }
            .filter { it.isFile && it.extension == "kt" }
            .flatMap { file ->
                val source = file.readText()
                if ("AppCoverSwatches" !in source) return@flatMap emptyList()
                sampler.findAll(literalOrComment.replace(source, " ")).map { file.relativeTo(root).invariantSeparatorsPath }.toList()
            }
    }
}
