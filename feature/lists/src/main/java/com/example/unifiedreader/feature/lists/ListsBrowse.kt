package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.ui.components.AppLetterStripDefaults

/** Where Lists is: All (the overview), Your lists, or one server's lists. */
sealed interface ListsFilter {
    data object All : ListsFilter

    data object Yours : ListsFilter

    data class Server(val sourceType: SourceType) : ListsFilter

    /** "all", "yours", "server:KAVITA": for the route's saved state and each place's choices. */
    val key: String
        get() = when (this) {
            All -> "all"
            Yours -> "yours"
            is Server -> "server:${sourceType.name}"
        }

    companion object {
        /** A saved key back; one this version doesn't know (the Smart chip's, say) is All. */
        fun fromKey(key: String?): ListsFilter = when {
            key == "yours" -> Yours
            key?.startsWith("server:") == true ->
                SourceType.entries.firstOrNull { it.name == key.removePrefix("server:") }?.let(::Server) ?: All
            else -> All
        }
    }
}

/** "All", "Your lists", "Kavita". */
fun ListsFilter.label(): String = when (this) {
    ListsFilter.All -> "All"
    ListsFilter.Yours -> "Your lists"
    is ListsFilter.Server -> sourceType.displayName()
}

/** How many lists a place's Recent holds. */
const val RecentLimit: Int = 6

/** How many books in your lists a search shows. */
const val FoundBookLimit: Int = 60

/**
 * Every list Lists works from: [own] (Want to read, Stalled, the user's and Finished, in the screen's
 * order) and [server] (every server's), with what this device keeps about each ([preferences])
 * and what What Lists shows leaves out ([showing]).
 */
class ListsCatalog(
    own: List<UserList>,
    val server: List<UserList>,
    val preferences: Map<String, ListPreference>,
    val showing: ListsShowing,
    val progressByItemId: Map<String, ItemProgressSummary>,
    private val sourceOrder: List<SourceType> = SourceType.entries.toList(),
) {
    private var recency = ListsRecency()

    /** The same lists, where the ones that [recency] holds keep their place in the orders by time. */
    fun holding(recency: ListsRecency): ListsCatalog =
        ListsCatalog(own, server, preferences, showing, progressByItemId, sourceOrder).also { it.recency = recency }

    /** The user's lists that can show at all: Stalled and Finished only while they hold a book. */
    val own: List<UserList> = own.filter { list -> !list.kind.worksItselfOut || list.entries.isNotEmpty() }

    fun preference(list: UserList): ListPreference = preferences[list.id] ?: ListPreference()

    /** Hidden one by one, or left out by a switch in What Lists shows. */
    fun isLeftOut(list: UserList): Boolean = preference(list).hidden || list.isLeftOutBy(showing)

    /** Every book read; an empty list never is, nor is Finished, which holds nothing else and would always fold away. */
    fun isFinished(list: UserList): Boolean {
        if (list.kind == UserListKind.Finished) return false
        return list.entries.isNotEmpty() && list.entries.size == list.folderCount &&
            list.entries.all { entry -> progressByItemId[entry.itemId]?.isFinished == true }
    }

    /** When the list was last opened: its page, or a book from it. */
    fun openedAt(list: UserList): Long = recency.openedAt(list, preference(list))

    /** When it was last opened or changed. */
    fun touchedAt(list: UserList): Long = recency.touchedAt(list, preference(list))

    /** The servers that have lists, in the order the app lists sources. */
    val servers: List<SourceType> = server.mapNotNull { it.server?.sourceType }.inRailOrder(sourceOrder)

    /** Every list of [filter]'s place, left-out ones too. */
    fun listsOf(filter: ListsFilter): List<UserList> = when (filter) {
        ListsFilter.All -> own + server
        ListsFilter.Yours -> own
        is ListsFilter.Server -> server.filter { list -> list.server?.sourceType == filter.sourceType }
    }

    internal fun isVisible(list: UserList): Boolean {
        if (isLeftOut(list)) return false
        return showing.finished != ListsFinished.Hide || preference(list).isPinned || !isFinished(list)
    }

    fun visibleOf(filter: ListsFilter): List<UserList> = listsOf(filter).filter(::isVisible)

    /** Count a folded list once in its place, even when All leaves it out of the pile. */
    internal val placeCounts by lazy {
        val filters: List<ListsFilter> = listOf(ListsFilter.Yours) + servers.map { ListsFilter.Server(it) }
        filters.associateWith { place -> visibleOf(place).size }
    }

    val places: List<Pair<ListsFilter, Int?>>
        get() = listOf(ListsFilter.All to null) + placeCounts.toList()
}

/** A server's lists that What Lists shows leaves out: someone else's, empty ones, Kavita's collections. */
fun UserList.isLeftOutBy(showing: ListsShowing): Boolean {
    val source = server?.sourceType ?: return false
    return (server.isOwned.not() && source in showing.hideOthers) ||
        (isEmptyFolder && source in showing.hideEmpty) ||
        (kind == UserListKind.ServerCollection && showing.hideCollections)
}

/** A server's lists on All: how many it shows in all, and the ones that are neither pinned nor read through. */
data class ListsServerRow(
    val filter: ListsFilter.Server,
    val count: Int,
    val lists: List<UserList>,
)

/** All, the overview: pinned lists, your lists, a row per server, and how many lists are hidden. */
data class ListsOverview(
    val pinned: List<UserList>,
    val yours: List<UserList>,
    val servers: List<ListsServerRow>,
    val hiddenCount: Int,
)

/**
 * The overview: every pinned list in the order pinned; your lists in the screen's order; then
 * each server's lists opened lately first and the rest by name. A pinned list
 * shows only among the pinned ones, and a finished one only while finished lists stay with the rest.
 */
fun ListsCatalog.overview(): ListsOverview {
    val visible = visibleOf(ListsFilter.All)
    val pinned = visible.filter { preference(it).isPinned }.sortedBy { preference(it).pinnedAtEpochMillis }
    val pinnedIds = pinned.mapTo(HashSet(), UserList::id)
    fun inRow(list: UserList) = list.id !in pinnedIds && (showing.finished != ListsFinished.Fold || !isFinished(list))
    val rows = servers.mapNotNull { source ->
        val filter = ListsFilter.Server(source)
        val shown = visibleOf(filter)
        if (shown.isEmpty()) return@mapNotNull null
        val candidates = shown.filter(::inRow)
        val opened = candidates.filter { openedAt(it) > 0L }.sortedByDescending(::openedAt)
        val rest = (candidates - opened.toSet()).sortedWith(byName)
        ListsServerRow(filter, count = placeCounts.getValue(filter), lists = opened + rest)
    }
    return ListsOverview(
        pinned = pinned,
        yours = visibleOf(ListsFilter.Yours).filter(::inRow),
        servers = rows,
        hiddenCount = listsOf(ListsFilter.All).count(::isLeftOut),
    )
}

/** A run of a place's lists under one letter (null: a section that isn't by name, or Finished after the letters). */
data class ListsGroup(
    val letter: Char?,
    val lists: List<UserList>,
)

/**
 * A place's page: its kinds with counts (none when it holds one kind), the sorts it offers,
 * the choice as it applies ([choice]), Recent, the lists in the sort's order under [heading]
 * ([groups] by letter when by name), then the finished and the hidden ones. [letters] are the
 * ones the letter strip offers, null when it doesn't show.
 */
data class ListsPlacePage(
    val filter: ListsFilter,
    val choice: ListsPlaceChoice,
    val kinds: List<Pair<ListsKind, Int>>,
    val sorts: List<ListsSort>,
    val recent: List<UserList>,
    val heading: String,
    val count: Int,
    val groups: List<ListsGroup>,
    val finished: List<UserList>,
    val hidden: List<UserList>,
    val letters: Set<Char>?,
)

fun ListsCatalog.placePage(filter: ListsFilter, choice: ListsPlaceChoice): ListsPlacePage {
    val all = listsOf(filter)
    val visible = all.filter(::isVisible)
    val offered = if (filter == ListsFilter.Yours) listOf(ListsKind.Smart) else ServerKinds
    val present = offered.filter { kind -> visible.any(kind::matches) }
    // Tabs while there is a choice: two kinds or more, or Your lists with smart lists among them.
    val kinds = if (present.size >= 2 || (filter == ListsFilter.Yours && present.isNotEmpty())) {
        listOf(ListsKind.All to visible.size) + present.map { kind -> kind to visible.count(kind::matches) }
    } else {
        emptyList()
    }
    val kind = choice.kind.takeIf { it == ListsKind.All || it in present } ?: ListsKind.All
    val sorts = buildList {
        add(ListsSort.Name)
        add(ListsSort.Recent)
        add(ListsSort.Size)
        if (visible.any { it.startYear != null }) add(ListsSort.Year)
    }
    val sort = choice.sort.takeIf { it in sorts } ?: ListsSort.Name
    val inKind = visible.filter(kind::matches)
    val (finished, open) = inKind.partition { list ->
        showing.finished == ListsFinished.Fold && !preference(list).isPinned && isFinished(list)
    }
    val sorted = sortLists(open, sort, filter)
    val groups = if (sort == ListsSort.Name) {
        val (last, named) = sorted.partition { it.kind == UserListKind.Finished }
        val byLetter = named.groupBy { AppLetterStripDefaults.letterOf(it.name) }
        AppLetterStripDefaults.lettersFor(byLetter.keys).mapNotNull { letter -> byLetter[letter]?.let { ListsGroup(letter, it) } } +
            listOfNotNull(ListsGroup(null, last).takeIf { last.isNotEmpty() })
    } else {
        listOf(ListsGroup(null, sorted))
    }
    return ListsPlacePage(
        filter = filter,
        choice = ListsPlaceChoice(kind, sort, choice.view),
        kinds = kinds,
        sorts = sorts,
        recent = if (sort == ListsSort.Recent) emptyList() else open.filter { openedAt(it) > 0L }.sortedByDescending(::openedAt).take(RecentLimit),
        heading = sort.heading,
        count = sorted.size,
        groups = groups,
        finished = finished,
        hidden = all.filter(kind::matches).filter(::isLeftOut),
        letters = if (sort == ListsSort.Name && sorted.size > AppLetterStripDefaults.minimumCount) groups.mapNotNull(ListsGroup::letter).toSet() else null,
    )
}

/**
 * [lists] in [sort]'s order. Recently opened keeps Want to read and Stalled first on Your lists,
 * then the rest by when each was opened or changed; on a server, by when each was opened. Finished is last in every sort.
 */
internal fun ListsCatalog.sortLists(lists: List<UserList>, sort: ListsSort, filter: ListsFilter): List<UserList> {
    val (last, others) = lists.partition { it.kind == UserListKind.Finished }
    return sortOthers(others, sort, filter) + last
}

private fun ListsCatalog.sortOthers(lists: List<UserList>, sort: ListsSort, filter: ListsFilter): List<UserList> = when (sort) {
    ListsSort.Name -> lists.sortedWith(byName)
    ListsSort.Recent -> if (filter == ListsFilter.Yours) {
        val builtIn = lists.filter { it.kind == UserListKind.WantToRead || it.kind == UserListKind.Stalled }
        builtIn + (lists - builtIn.toSet()).sortedByDescending(::touchedAt)
    } else {
        lists.sortedWith(compareByDescending<UserList>(::openedAt).then(byName))
    }
    ListsSort.Size -> lists.sortedWith(compareByDescending<UserList> { it.folderCount }.then(byName))
    ListsSort.Year -> lists.sortedWith(compareBy<UserList, Int?>(nullsLast()) { it.startYear }.then(byName))
}

private val ServerKinds = listOf(ListsKind.ReadingLists, ListsKind.Collections, ListsKind.MagicShelves, ListsKind.Shelves)

private val byName: Comparator<UserList> = compareBy(String.CASE_INSENSITIVE_ORDER, UserList::name)

/** A book in your lists that a search found, with the lists holding it. */
data class ListsFoundBook(
    val entry: UserListEntry,
    val lists: List<UserList>,
)

/** A search on Lists: the lists named like it, then the books in your lists that are. */
data class ListsSearchResult(
    val lists: List<UserList>,
    val books: List<ListsFoundBook>,
)

/** Where a found book is: "In Blood Moon Rising, 2 of 18 · Night Run", a reading order saying its place. */
fun ListsFoundBook.whereLine(): String = "In " + lists.joinToString(" · ") { list ->
    val count = list.folderCount
    if (list.isReadingOrder && count != null) {
        val number = list.sortedEntries().indexOfFirst { it.itemId == entry.itemId } + 1
        "${list.name}, $number of $count"
    } else {
        list.name
    }
}

/**
 * A list row's line: what it is (unless [withKind] is false, under a kind's tab), how big, how far
 * you are and, for a Kavita reading list, its years. "Reading list · 9 of 22 read · 2019–2020",
 * "Collection · 9 series", "Shelf · 55 books · 21 read"; your own lists as their tiles say.
 */
fun UserList.rowLine(progressByItemId: Map<String, ItemProgressSummary>, withKind: Boolean = true): String {
    val count = folderCount
    if (count == null || (server != null && count == 0)) return serverLineWithoutBooks(withKind)
    val read = entries.count { entry -> progressByItemId[entry.itemId]?.isFinished == true }
    val books = bookCountLabel(count).lowercase()
    val parts = when (kind) {
        UserListKind.ServerReadingList -> listOf(
            "Reading list".takeIf { withKind },
            if (read > 0) "$read of $count read" else if (count == 1) "1 issue" else "$count issues",
            yearsLabel(),
        )
        UserListKind.ServerCollection -> listOf("Collection".takeIf { withKind }, "$count series")
        UserListKind.ServerMagicShelf -> listOf("Magic shelf".takeIf { withKind }, books)
        UserListKind.ServerShelf -> listOf("Shelf".takeIf { withKind }, books, "$read read".takeIf { read > 0 })
        else -> listOf(tileCaption(progressByItemId))
    }
    return parts.filterNotNull().joinToString(" · ").replaceFirstChar(Char::uppercaseChar)
}

/** "2019–2020", "2021", or null for a list with no years. */
fun UserList.yearsLabel(): String? {
    val start = startYear ?: return null
    val end = endYear?.takeIf { it > start } ?: return start.toString()
    return "$start–$end"
}

/** How far through a reading order you are, for its row's bar: null until something is read, and once all is. */
fun UserList.readFraction(progressByItemId: Map<String, ItemProgressSummary>): Float? {
    val count = folderCount
    if (!isReadingOrder || count == null) return null
    val read = entries.count { entry -> progressByItemId[entry.itemId]?.isFinished == true }
    return if (read in 1 until count) read.toFloat() / count else null
}
