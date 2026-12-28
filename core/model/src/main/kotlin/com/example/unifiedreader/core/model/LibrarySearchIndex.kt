package com.example.unifiedreader.core.model

import java.text.Normalizer
import java.util.Locale

fun applyLibrarySearch(
    items: List<ReadableItem>,
    query: String,
    tieBreaker: Comparator<ReadableItem>? = null,
    preserveInputOrder: Boolean = false,
): List<ReadableItem> {
    return items.searchItems(query, tieBreaker, preserveInputOrder, {}) { _, item ->
        item.searchValues(String::normalizedSearchText)
    }
}

/** One catalog, used serially by the open panel. Keep the completed prefix when a query is cancelled. */
class LibrarySearchIndex internal constructor(
    private val items: List<ReadableItem>,
    private val normalize: (String) -> String,
) {
    constructor(items: List<ReadableItem>) : this(items, String::normalizedSearchText)

    private val values = mutableListOf<SearchValues>()

    fun search(
        query: String,
        tieBreaker: Comparator<ReadableItem>? = null,
        checkActive: () -> Unit,
    ): List<ReadableItem> = items.searchItems(query, tieBreaker, false, checkActive) { index, item ->
        values.getOrNull(index) ?: item.searchValues(normalize).also { values.add(it) }
    }
}

private fun List<ReadableItem>.searchItems(
    query: String,
    tieBreaker: Comparator<ReadableItem>?,
    preserveInputOrder: Boolean,
    checkActive: () -> Unit,
    valuesAt: (Int, ReadableItem) -> SearchValues,
): List<ReadableItem> {
    val tokens = query.normalizedSearchText()
        .split(Whitespace)
        .filter(String::isNotBlank)
    if (tokens.isEmpty()) return this
    val phrase = tokens.joinToString(" ")
    val matches = mapIndexedNotNullTo(mutableListOf<LibrarySearchMatch>()) { index, item ->
        checkActive()
        valuesAt(index, item).rank(tokens, phrase)?.let { rank ->
            LibrarySearchMatch(
                item = item,
                rank = rank,
                originalIndex = index,
            )
        }
    }
    if (!preserveInputOrder) {
        val comparator = librarySearchMatchComparator(tieBreaker)
        matches.sortWith { left, right ->
            checkActive()
            comparator.compare(left, right)
        }
    }
    return matches.map {
        checkActive()
        it.item
    }
}

private fun librarySearchMatchComparator(
    tieBreaker: Comparator<ReadableItem>?,
): Comparator<LibrarySearchMatch> = Comparator { left, right ->
    left.rank.compareTo(right.rank)
        .takeIf { it != 0 }
        ?: tieBreaker?.compare(left.item, right.item)?.takeIf { it != 0 }
        ?: if (tieBreaker == null) {
            left.item.libraryDisplayLabel().compareTo(right.item.libraryDisplayLabel(), ignoreCase = true)
                .takeIf { it != 0 }
                ?: left.originalIndex.compareTo(right.originalIndex)
        } else {
            left.originalIndex.compareTo(right.originalIndex)
        }
}

private class SearchValues(
    val primaryValues: List<String>,
    val secondaryValues: List<String>,
    val metadataValues: List<String>,
) {
    val primaryWords = primaryValues.map { it.split(Whitespace).filter(String::isNotBlank) }
}

private fun ReadableItem.searchValues(normalize: (String) -> String): SearchValues {
    val facets = facetMetadata()
    val primaryValues = listOfNotNull(
        title,
        libraryDisplayLabel(),
        libraryPrimaryText(),
        comicMetadata?.series,
        bookMetadata?.seriesName,
    ).distinct().map(normalize).filter(String::isNotBlank)
    val secondaryValues = listOfNotNull(
        librarySecondaryText(),
        comicMetadata?.issueTitle,
        bookMetadata?.primaryAuthor(),
    )
        .plus(facets.authors)
        .distinct().map(normalize).filter(String::isNotBlank)
    val metadataValues = listOfNotNull(
        description,
        format.name,
        comicMetadata?.volume,
        comicMetadata?.issueNumber,
    )
        .plus(facets.publishers)
        .plus(facets.genres)
        .plus(facets.tags)
        .plus(facets.languages)
        .distinct().map(normalize).filter(String::isNotBlank)

    return SearchValues(primaryValues, secondaryValues, metadataValues)
}

private const val SecondaryRank = 3
private const val MetadataRank = 4

private fun SearchValues.rank(tokens: List<String>, phrase: String): Int? =
    when {
        primaryValues.any { value -> value == phrase } -> 0
        primaryWords.any { words -> words.containsWordPrefixSequence(tokens) } -> 1
        primaryValues.any { value -> tokens.all(value::contains) } -> 2
        secondaryValues.any { value -> tokens.all(value::contains) } -> SecondaryRank
        metadataValues.any { value -> tokens.all(value::contains) } -> MetadataRank
        else -> null
    }

private val Whitespace = Regex("""\s+""")

private fun List<String>.containsWordPrefixSequence(tokens: List<String>): Boolean =
    (0..size - tokens.size).any { start ->
        tokens.indices.all { offset -> this[start + offset].startsWith(tokens[offset]) }
    }

private data class LibrarySearchMatch(
    val item: ReadableItem,
    val rank: Int,
    val originalIndex: Int,
)

/** Case and accents don't count: "cafe" finds "Café", "pokemon" finds "Pokémon", "елка" finds "Ёлка". */
internal fun String.normalizedSearchText(): String =
    Normalizer.normalize(trim(), Normalizer.Form.NFKD)
        .lowercase(Locale.ROOT)
        .replace(SearchAccents, "")

private val SearchAccents = Regex("""\p{M}+""")
