package com.example.unifiedreader

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import com.example.unifiedreader.data.bookorbit.BookOrbitPage
import com.example.unifiedreader.data.bookorbit.BookOrbitPageValidation

internal fun LibrarySyncState.withContent(
    libraries: List<Library>,
    entries: List<BookOrbitCatalogEntry>,
): LibrarySyncState {
    val total = entries.groupingBy { it.item.libraryId }.eachCount()
    val comics = entries.asSequence().filter { it.item.kind == ReadableItemKind.COMIC }
        .groupingBy { it.item.libraryId }.eachCount()
    return copy(
        comicLibraries = comics.keys,
        seriesDefaults = libraries.associate { it.id to (comics.getOrDefault(it.id, 0) > total.getOrDefault(it.id, 0) / 2) },
    )
}

internal fun Library.withContent(choice: LibrarySyncState) =
    if (id in choice.comicLibraries) copy(contentType = LibraryContentType.COMICS) else this

/** Read series metadata in pages. Only ties need the server's own series order (the catalog is by date). */
internal suspend fun BookOrbitApi.withSeries(
    entries: List<BookOrbitCatalogEntry>,
    choice: LibrarySyncState,
): List<BookOrbitCatalogEntry> {
    val groups = entries.filter { it.item.remoteSeries != null }.groupBy { checkNotNull(it.item.remoteSeries).id }
    if (groups.isEmpty()) return entries
    val covers = seriesCovers(groups)
    val order = mutableMapOf<String, Int>()
    for ((id, members) in groups) {
        if (members.distinctBy { it.item.remoteSeries?.number }.size == members.size) continue
        val books = allPages { catalog.getSeriesBooks(id, page = it) }
        books.forEachIndexed { index, book -> book.id?.let { order[it.toString()] = index } }
        // A newly added book may not be in the series response yet. Keep catalog order for these.
        members.forEachIndexed { index, entry ->
            entry.item.remoteId?.let { order.putIfAbsent(it, books.size + index) }
        }
    }
    return entries.map { entry ->
        val item = entry.item
        val series = item.remoteSeries ?: return@map entry
        entry.copy(item = item.copy(
            remoteSeries = series.copy(
                grouped = choice.showsSeries(item.libraryId),
                serverOrder = order[item.remoteId] ?: 0,
            ),
            seriesCoverUrl = covers[series.id],
        ))
    }
}

private suspend fun <T> allPages(load: suspend (Int) -> BookOrbitPage<T>): List<T> = buildList {
    forEachPage(load) { addAll(it) }
}

internal suspend fun <T> forEachPage(load: suspend (Int) -> BookOrbitPage<T>, consume: (List<T>) -> Unit) {
    var count = 0
    var page = 0
    var total: Int? = null
    do {
        val result = load(page)
        if (total == null) total = result.total
        requireOrbit(BookOrbitPageValidation.check(result, page, total, count) == BookOrbitPageValidation.VALID)
        consume(result.items)
        count += result.items.size
        page++
    } while (count < result.total)
}

private suspend fun BookOrbitApi.seriesCovers(groups: Map<Long, List<BookOrbitCatalogEntry>>): Map<Long, String> {
    val covers = mutableMapOf<Long, String>()
    for (series in allPages { catalog.getSeries(page = it) }) {
        val id = series.id
        val cover = series.coverBookIds.firstOrNull()
        val members = groups[id]
        if (id == null || cover == null || members == null) continue
        covers[id] = members.firstOrNull { it.item.remoteId == cover.toString() }?.item?.coverUrl
            ?: media.thumbnailUrl(cover)
    }
    return covers
}
