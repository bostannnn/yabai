package com.example.unifiedreader.ui.components

import java.io.File
import org.junit.Assert.assertTrue
import org.junit.Test

class BookCoverRuleTest {
    private val rawJacket = Regex(
        """\b(LibraryCover|ResolvedLibraryCover|VisibleResolvedLibraryCover|BucketedCoverImage|CoverArtwork|""" +
            """rememberLibraryCoverImageRequest|LibraryFilmCover|LibraryCoverPlaceholder|DrawBookCover)\b""",
    )
    private val coilJacket = Regex("""\b(AsyncImage|SubcomposeAsyncImage|rememberAsyncImagePainter)\s*\(""")
    private val rawUrl = Regex("""\.data\(\s*\w+\.coverUrl\b""")

    @Test
    fun featuresCannotDrawJacketsWithoutTheSharedRequestPolicy() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val modules = root.resolve("feature").listFiles().orEmpty().filter(File::isDirectory) + root.resolve("app")
        val violations = modules.filterNot { it.name == "library-covers" }.flatMap { module ->
            module.resolve("src/main").walkTopDown().filter { it.extension == "kt" }.mapNotNull { file ->
                val code = file.readText()
                val raw = rawJacket.containsMatchIn(code) || rawUrl.containsMatchIn(code)
                val image = coilJacket.containsMatchIn(code) && ("coverUrl" in code || "ReadableItem" in code)
                file.relativeTo(root).takeIf { raw || image }
            }
        }
        assertTrue("Use BookCover for book jackets in ${violations.joinToString()}", violations.isEmpty())
    }
}
