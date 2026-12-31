package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.bookCountLabel as modelBookCountLabel
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.library.LibraryItemListMembership
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.ui.components.appCount

/** A list's book with what the library knows about it now: [item] is null once it has left the library. */
data class UserListBook(
    val entry: UserListEntry,
    val item: ReadableItem?,
    val progress: ItemProgressSummary?,
) {
    val isMissing: Boolean
        get() = item == null

    val isFinished: Boolean
        get() = progress?.isFinished == true
}

/** How long a started book may sit unopened before it counts as stalled. */
const val StalledAfterMillis: Long = 21L * 24 * 60 * 60 * 1000

/** The entries in the order the list shows them. */
fun UserList.sortedEntries(): List<UserListEntry> =
    if (fixedShelfOrder) entries.sortedBy(UserListEntry::position) else sortEntries(entries, order)

/** [entries] in [order]: Your order by position, Date added newest first, Title, Published oldest first (undated last). */
fun sortEntries(entries: List<UserListEntry>, order: UserListOrder): List<UserListEntry> = when (order) {
    UserListOrder.Custom -> entries.sortedBy(UserListEntry::position)
    UserListOrder.DateAdded -> entries.sortedByDescending(UserListEntry::addedAtEpochMillis)
    UserListOrder.Title -> entries.sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER, UserListEntry::sortTitle))
    UserListOrder.Published -> entries.sortedWith(
        compareBy<UserListEntry, Int?>(nullsLast()) { it.publishedYear }.thenBy(String.CASE_INSENSITIVE_ORDER, UserListEntry::sortTitle),
    )
}

/** The list's books in its order, each matched to the library's item and progress. */
fun UserList.books(
    itemsById: Map<String, ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
): List<UserListBook> = sortedEntries().map { entry ->
    val item = itemsById[entry.itemId]
    // A collection's book series is found as its book, whose progress it shows.
    val progress = progressByItemId[item?.id ?: entry.itemId]
    UserListBook(
        entry = entry,
        item = item,
        // A series in Finished has no progress of its own, and a book read to its last screen may not be marked read.
        progress = if (kind == UserListKind.Finished) (progress ?: ReadToTheEnd).copy(isFinished = true) else progress,
    )
}

private val ReadToTheEnd = ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true)

/** The first book in the list's order that is still there and not finished: what Continue opens. */
fun List<UserListBook>.nextToRead(): UserListBook? = firstOrNull { book -> !book.isMissing && !book.isFinished }

/**
 * Stalled, worked out: books in progress ([readingStatus], as the library counts them) and not opened
 * for [stalledAfterMillis], every source, the most recently opened first.
 */
fun stalledList(
    items: Collection<ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
    nowEpochMillis: Long,
    stalledAfterMillis: Long = StalledAfterMillis,
): UserList {
    val cutoff = nowEpochMillis - stalledAfterMillis
    val stalled = items
        .asSequence()
        .filterNot { item -> item.isSeriesContainer() }
        .mapNotNull { item -> progressByItemId[item.id]?.let { progress -> item to progress } }
        .filter { (_, progress) ->
            progress.readingStatus() == LibraryReadingStatus.IN_PROGRESS && progress.lastReadAtEpochMillis in 1..cutoff
        }
        .distinctBy { (item, _) -> item.id }
        .sortedByDescending { (_, progress) -> progress.lastReadAtEpochMillis }
        .toList()
    return UserList(
        id = UserListIds.Stalled,
        name = "Stalled",
        description = "Books you started and haven't opened for three weeks.",
        kind = UserListKind.Stalled,
        order = UserListOrder.DateAdded,
        hideFinished = false,
        createdAtEpochMillis = 0L,
        updatedAtEpochMillis = nowEpochMillis,
        lastOpenedAtEpochMillis = 0L,
        entries = stalled.mapIndexed { index, (item, progress) ->
            item.toUserListEntry(position = index, addedAtEpochMillis = progress.lastReadAtEpochMillis)
        },
    )
}

/** The reading order under way: the one opened from most recently that still has a book to read. */
data class UserListUnderWay(
    val list: UserList,
    val next: UserListBook,
    val position: Int,
    val count: Int,
    val finishedCount: Int,
)

fun readingOrderUnderWay(
    lists: List<UserList>,
    itemsById: Map<String, ReadableItem>,
    progressByItemId: Map<String, ItemProgressSummary>,
): UserListUnderWay? = lists
    .asSequence()
    .filter { list -> list.isReadingOrder && list.isEditable && list.lastOpenedAtEpochMillis > 0L }
    .sortedByDescending(UserList::lastOpenedAtEpochMillis)
    .firstNotNullOfOrNull { list ->
        val books = list.books(itemsById, progressByItemId)
        val next = books.nextToRead() ?: return@firstNotNullOfOrNull null
        UserListUnderWay(
            list = list,
            next = next,
            position = books.indexOf(next) + 1,
            count = books.size,
            finishedCount = books.count(UserListBook::isFinished),
        )
    }

/**
 * Lists on the Lists screen: Want to read, Stalled, then the user's and the smart ones, most recently opened or changed
 * first, and Finished after them all.
 */
fun orderedForScreen(
    stored: List<UserList>, stalled: UserList, finished: UserList, recency: ListsRecency = ListsRecency(),
): List<UserList> {
    val wantToRead = stored.filter { it.kind == UserListKind.WantToRead }
    val own = stored
        .filter { it.kind == UserListKind.User || it.kind == UserListKind.Smart }
        .sortedByDescending { recency.touchedAt(it, preference = null) }
    return wantToRead + stalled + own + finished
}

/** "9 books", "1 book", "No books yet". */
fun bookCountLabel(count: Int): String =
    if (count == 0) "No books yet" else modelBookCountLabel(count, ::appCount)

/** A list tile's line: "6 of 14 read", "9 books", "Updates itself · 4", "Shelf · 5 books", "Reading list · 32 issues". */
fun UserList.tileCaption(progressByItemId: Map<String, ItemProgressSummary>): String {
    val count = folderCount
    if (count == null || (server != null && count == 0)) return serverLineWithoutBooks(withKind = true)
    return when {
        kind == UserListKind.Stalled -> if (count == 0) "Nothing stalled" else "Updates itself · ${appCount(count)}"
        kind == UserListKind.Finished -> if (count == 0) "Nothing finished yet" else "Updates itself · ${appCount(count)}"
        kind == UserListKind.Smart -> if (count == 0) "Updates itself · nothing now" else "Updates itself · ${appCount(count)}"
        kind == UserListKind.ServerShelf -> "Shelf · ${bookCountLabel(count).lowercase()}"
        kind == UserListKind.ServerMagicShelf -> "Magic shelf · ${bookCountLabel(count).lowercase()}"
        kind == UserListKind.ServerCollection -> "Collection · $count series"
        kind == UserListKind.ServerReadingList -> {
            val read = entries.count { entry -> progressByItemId[entry.itemId]?.isFinished == true }
            val issues = if (count == 1) "1 issue" else "$count issues"
            if (read > 0) "Reading list · $read of $count read" else "Reading list · $issues"
        }
        isReadingOrder && count > 0 -> {
            val read = entries.count { entry -> progressByItemId[entry.itemId]?.isFinished == true }
            if (read > 0) "$read of $count read" else bookCountLabel(count)
        }
        else -> bookCountLabel(count)
    }
}

/**
 * The lists that hold [itemId], for its book page: Want to read, the user's lists and smart lists,
 * then the servers' lists (magic shelves among them), never Stalled or Finished. In an order the line says
 * where the book is; otherwise what the list is and its size.
 */
fun bookListMemberships(itemId: String, lists: List<UserList>): List<LibraryItemListMembership> = lists
    .filter { list -> !list.kind.worksItselfOut && list.contains(itemId) }
    .sortedBy { list -> if (list.kind == UserListKind.WantToRead) 0 else if (list.server == null) 1 else 2 }
    .map { list ->
        val count = list.folderCount ?: list.entries.size
        val source = list.server?.sourceType?.displayName().orEmpty()
        val size = bookCountLabel(count).lowercase()
        val line = when {
            list.isReadingOrder -> {
                val number = list.sortedEntries().indexOfFirst { it.itemId == itemId } + 1
                "Number $number of $count · Read next follows this list"
            }
            list.kind == UserListKind.ServerShelf -> "$source shelf · $size"
            list.kind == UserListKind.ServerMagicShelf -> "$source magic shelf · $size"
            list.kind == UserListKind.Smart -> "Smart list · $size"
            list.kind == UserListKind.User -> "Your list · $size"
            else -> bookCountLabel(count)
        }
        LibraryItemListMembership(listId = list.id, name = list.name, line = line)
    }

/** A list page's facts: "14 books · 6 read". */
fun List<UserListBook>.summaryLine(): String {
    val read = count(UserListBook::isFinished)
    val missing = count { it.isMissing && it.entry.itemId.startsWith("cbl:") }
    val summary = if (read == 0) bookCountLabel(size) else "${bookCountLabel(size)} · $read read"
    return if (missing == 0) summary else "$summary · $missing missing"
}

private fun UserListEntry.sortTitle(): String = primaryText ?: title
