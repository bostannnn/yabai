package com.example.unifiedreader.ui.components

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ReuseIndexRuleTest {
    private val row = Regex(
        """\| [^|]+ \| \[(`[\w.]+`(?:, `[\w.]+`)*)\]\((\.\./[^)]+\.kt)\) \| `([\w:-]+)` \|""",
    )
    private val multilineText = Regex("""(?s)/\*.*?\*/|"{3}.*?"{3}""")
    private val declaration = Regex(
        """(?m)^[ \t]*(?:\w+[ \t]+)*(?:fun|class|object|val)[ \t]+""" +
            """(?:<[^\n(]+>[ \t]+)?((?:[\w<>?, *]+\.)*\w+)\b""",
    )

    @Test
    fun everyReuseRowLinksToItsDeclarations() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val index = root.resolve("docs/REUSE.md")
        val rows = index.readLines().map(String::trim).filter {
            it.startsWith('|') && it != "| I need | Use | Module |" && it != "|---|---|---|"
        }
        assertTrue("No reuse entries in $index", rows.isNotEmpty())
        rows.forEach { line ->
            val match = requireNotNull(row.matchEntire(line)) { "Malformed reuse row: $line" }
            val (labels, path, module) = match.destructured
            val file = index.parentFile.resolve(path).normalize()
            val owner = root.resolve(module.replace(':', '/')).resolve("src")
            assertTrue("Wrong module in $line", file.startsWith(owner))
            assertTrue("Missing file in $line", file.isFile)
            val names = labels.split(", ").map { it.removeSurrounding("`") }
            val missing = missingNames(names, file.readText())
            assertTrue("Missing ${missing.joinToString()} in $line", missing.isEmpty())
        }
    }

    @Test
    fun extensionsCountButCallsAndLongerNamesDoNot() {
        val source = """
            fun <T> List<T>.movedItem() = this
            internal val Status.glyph get() = icon()
            data class BookRow(val title: String)
            object Icons
            /*
            fun Book()
            */
        """.trimIndent()
        val names = listOf("movedItem", "Status.glyph", "BookRow", "Icons", "icon", "Book", "Other.glyph")
        assertEquals(listOf("icon", "Book", "Other.glyph"), missingNames(names, source))
    }

    private fun missingNames(names: List<String>, source: String): List<String> {
        val code = multilineText.replace(source, "")
        val declared = declaration.findAll(code).map { it.groupValues[1] }.toSet()
        return names.filterNot { name -> declared.any { it == name || it.substringAfterLast('.') == name } }
    }
}
