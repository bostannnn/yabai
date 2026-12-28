package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppSearchWords

/** A list may have an older copy of a book than another list. Keep every visible membership. */
fun ListsCatalog.search(
    query: String,
    itemsById: Map<String, ReadableItem> = emptyMap(),
    checkActive: () -> Unit = {},
): ListsSearchResult {
    if (query.isBlank()) return ListsSearchResult(emptyList(), emptyList())
    val words = AppSearchWords(query)
    val scope = visibleOf(ListsFilter.All).filterNot { showing.finished == ListsFinished.Hide && isFinished(it) }
    val matches = mutableMapOf<String, UserListEntry>()
    for (list in scope) {
        for (entry in list.entries) {
            checkActive()
            if (entry.itemId !in matches && entry.matches(words, itemsById[entry.itemId])) matches[entry.itemId] = entry
        }
    }
    val entries = matches.values.sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER, UserListEntry::title)).take(FoundBookLimit)
    val memberships = entries.associate { it.itemId to linkedSetOf<String>() }
    val listsById = scope.associateBy(UserList::id)
    for (list in scope) {
        for (entry in list.entries) {
            checkActive()
            memberships[entry.itemId]?.add(list.id)
        }
    }
    return ListsSearchResult(
        lists = scope.filter { words.matches(it.name) }.sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER, UserList::name)),
        books = entries.map { entry -> ListsFoundBook(entry, memberships.getValue(entry.itemId).map(listsById::getValue)) },
    )
}

private fun UserListEntry.matches(words: AppSearchWords, item: ReadableItem?): Boolean =
    listOfNotNull(
        title, primaryText, secondaryText, item?.title, item?.librarySecondaryText(),
        item?.comicMetadata?.series, item?.bookMetadata?.seriesName,
    ).distinct().any(words::matches)

internal fun ListsFoundBook.byline(item: ReadableItem, title: String): String? =
    listOfNotNull(
        item.comicMetadata?.series, entry.primaryText, item.librarySecondaryText(), entry.secondaryText, item.bookMetadata?.seriesName,
    ).firstOrNull { it.isNotBlank() && !it.equals(title, ignoreCase = true) && !it.equals(entry.title, ignoreCase = true) }

internal fun searchLibraryLabel(libraryName: String, query: String): String = "Search $libraryName for “${query.trim()}”"
