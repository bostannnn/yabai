package com.example.unifiedreader.ui.components

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import java.text.BreakIterator
import java.text.Normalizer
import java.util.Locale

/** The same words drive filtering and the coloured letters in list and book rows. */
class AppSearchWords(query: String) {
    private val words = fold(query).split(Whitespace).filter(String::isNotBlank).distinct()

    fun matches(text: String): Boolean {
        val value = fold(text)
        return words.isNotEmpty() && words.all(value::contains)
    }

    /** Map the folded offsets back to whole characters, including decomposed accents. */
    internal fun mark(text: String, color: Color): AnnotatedString = buildAnnotatedString {
        append(text)
        val boundaries = BreakIterator.getCharacterInstance(Locale.ROOT)
        boundaries.setText(text)
        val offsets = mutableListOf<Int>()
        val value = buildString {
            var start = boundaries.first()
            var end = boundaries.next()
            while (end != BreakIterator.DONE) {
                val part = fold(text.substring(start, end))
                append(part)
                repeat(part.length) { offsets.add(start) }
                start = end
                end = boundaries.next()
            }
        }
        for (word in words) {
            var index = value.indexOf(word)
            while (index >= 0) {
                val end = boundaries.following(offsets[index + word.length - 1])
                addStyle(SpanStyle(color = color), offsets[index], end)
                index = value.indexOf(word, index + word.length)
            }
        }
    }

    private fun fold(text: String): String =
        Normalizer.normalize(text, Normalizer.Form.NFKD).lowercase(Locale.ROOT).replace(Marks, "")

    private companion object {
        val Whitespace = Regex("""\s+""")
        val Marks = Regex("""\p{M}+""")
    }
}

@Composable
internal fun searchText(text: String, highlight: String?): AnnotatedString {
    val accent = MaterialTheme.colorScheme.primary
    return remember(text, highlight, accent) {
        if (highlight.isNullOrBlank()) AnnotatedString(text) else AppSearchWords(highlight).mark(text, accent)
    }
}
