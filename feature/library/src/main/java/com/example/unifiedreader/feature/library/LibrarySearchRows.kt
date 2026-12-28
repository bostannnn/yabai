package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.ReadableItem
import java.text.Normalizer

internal enum class SearchSection { Hint, RecentlyRead, FilterBy, Books, ShowAll, NoMatches }

/** The list never truncates the count it promises on Show all. An empty series query keeps the grid. */
internal class LibrarySearchRows(
    val sections: List<SearchSection>,
    val books: List<ReadableItem>,
    val count: Int,
) {
    fun firstResult(): ReadableItem? = books.firstOrNull().takeIf { SearchSection.Books in sections }
}

/** What the search is over: whether its words name tags, a series' issues, books being picked for a list. */
internal data class SearchPlace(val hasTags: Boolean, val inSeries: Boolean, val picking: Boolean)

internal fun librarySearchRows(
    query: String,
    matches: List<ReadableItem>,
    place: SearchPlace,
    current: Boolean,
): LibrarySearchRows {
    val (hasTags, inSeries, picking) = place
    val sections = buildList {
        when {
            query.isBlank() && inSeries -> Unit
            query.isBlank() -> add(if (matches.isEmpty()) SearchSection.Hint else SearchSection.RecentlyRead)
            !current -> Unit
            else -> {
                if (hasTags && !inSeries) add(SearchSection.FilterBy)
                if (matches.isNotEmpty()) {
                    add(SearchSection.Books)
                    if (!picking && (!inSeries || matches.size > LibrarySearchPanelMaxRows)) add(SearchSection.ShowAll)
                }
                if (isEmpty()) add(SearchSection.NoMatches)
            }
        }
    }
    return LibrarySearchRows(sections, matches.take(LibrarySearchPanelMaxRows), matches.size)
}

internal const val LibrarySearchPanelMaxRows = 50

/** Keep marks in the original UTF-16 offsets even when an accent was written as a separate character. */
internal fun searchTitleMarks(title: String, query: String): List<IntRange> {
    val offsets = mutableListOf<Int>()
    val text = buildString {
        for ((index, char) in title.withIndex()) {
            val part = char.toString().searchLetters()
            repeat(part.length) { offsets.add(index) }
            append(part)
        }
    }
    offsets.add(title.length)
    return query.searchLetters().split(SearchSpace).filter(String::isNotEmpty).distinct().flatMap { word ->
        buildList {
            var start = text.indexOf(word)
            while (start >= 0) {
                add(offsets[start] until offsets[start + word.length])
                start = text.indexOf(word, start + word.length)
            }
        }
    }.sortedBy(IntRange::first)
}

private val SearchSpace = Regex("""\s+""")
private val CombiningMarks = Regex("""\p{M}+""")
private fun String.searchLetters(): String = Normalizer.normalize(lowercase(), Normalizer.Form.NFKD).replace(CombiningMarks, "")

/** Only the issue's own title and number, including the displayed "Issue 12" or "Volume 3". */
internal fun List<ReadableItem>.searchSeriesIssues(query: String, checkActive: () -> Unit = {}): List<ReadableItem> {
    val words = query.searchLetters().replace("#", "").split(SearchSpace).filter(String::isNotEmpty)
    val order = canonicalSeriesIssueComparator()
    if (words.isEmpty()) return emptyList()
    return filter { item ->
        checkActive()
        val title = listOfNotNull(
            item.title, itemSeriesBrowsePrimaryText(item), item.comicMetadata?.issueTitle, item.comicMetadata?.issueNumber,
        ).joinToString(" ").searchLetters()
        words.all(title::contains)
    }.sortedWith { left, right ->
        checkActive()
        order.compare(left, right)
    }
}
