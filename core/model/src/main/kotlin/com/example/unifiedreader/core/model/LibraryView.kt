package com.example.unifiedreader.core.model

import com.example.unifiedreader.SourceCapability

/**
 * What the library's heading names and its menu picks: every book, or one part of the library. It is never
 * saved by itself: [libraryView] reads it off the filters and [withView] writes it into them, so the kept
 * filters and a list saved from them hold it already.
 */
sealed interface LibraryView {
    data object All : LibraryView

    data object InProgress : LibraryView

    data object OnHold : LibraryView

    data object Dropped : LibraryView

    data object NotStarted : LibraryView

    data object OnThisDevice : LibraryView

    /** One of the server's own libraries, by its id. */
    data class Library(val id: String) : LibraryView
}

/** The filter section that holds this view's one value; null for every book. */
val LibraryView.filterPanel: LibraryFilterPanel?
    get() = when (this) {
        LibraryView.All -> null
        LibraryView.InProgress, LibraryView.OnHold, LibraryView.Dropped, LibraryView.NotStarted -> LibraryFilterPanel.ReadingStatus
        LibraryView.OnThisDevice -> LibraryFilterPanel.Location
        is LibraryView.Library -> LibraryFilterPanel.Library
    }

/**
 * The views [source] offers, in the menu's order. A local library's books are all on this device, and only a
 * server that sorts its books into libraries itself (Kavita or BookOrbit) has them here; a single one is no choice.
 */
fun libraryViews(source: SourceType, libraryIds: List<String> = emptyList()): List<LibraryView> = buildList {
    add(LibraryView.All)
    add(LibraryView.InProgress)
    if (source.offersSetAside) {
        add(LibraryView.OnHold)
        add(LibraryView.Dropped)
    }
    add(LibraryView.NotStarted)
    if (source.offersOnThisDevice) add(LibraryView.OnThisDevice)
    if (source.offersLibraryViews && libraryIds.size > 1) addAll(libraryIds.map(LibraryView::Library))
}

/**
 * The view these filters hold: the first of status, place and library that is picked down to one value a view
 * stands for. Any other pick beside it stays a filter, and so do Finished and two statuses at once.
 */
fun LibraryFilterState.libraryView(source: SourceType): LibraryView = when {
    readingStatuses == setOf(LibraryReadingStatus.IN_PROGRESS) -> LibraryView.InProgress
    source.offersSetAside && readingStatuses == setOf(LibraryReadingStatus.ON_HOLD) -> LibraryView.OnHold
    source.offersSetAside && readingStatuses == setOf(LibraryReadingStatus.DROPPED) -> LibraryView.Dropped
    readingStatuses == setOf(LibraryReadingStatus.NOT_STARTED) -> LibraryView.NotStarted
    source.offersOnThisDevice && fileLocations == setOf(LibraryFileLocation.LOCAL) -> LibraryView.OnThisDevice
    source.offersLibraryViews && libraries.size == 1 -> LibraryView.Library(libraries.single())
    else -> LibraryView.All
}

/** The filters beside [view], which the heading already names: what the Filter button counts and the chips say. */
fun LibraryFilterState.besides(view: LibraryView): LibraryFilterState = view.filterPanel?.let(::without) ?: this

/**
 * These filters showing [view] instead of the view they hold; the other filters stay. A second pick a view
 * could stand for goes with the old view (In progress, narrowed to this device), or it would become the new one.
 */
fun LibraryFilterState.withView(view: LibraryView, source: SourceType): LibraryFilterState {
    if (view == libraryView(source)) return this
    var others = this
    while (true) others = others.without(others.libraryView(source).filterPanel ?: break)
    return when (view) {
        LibraryView.All -> others
        LibraryView.InProgress -> others.copy(readingStatuses = setOf(LibraryReadingStatus.IN_PROGRESS))
        LibraryView.OnHold -> others.copy(readingStatuses = setOf(LibraryReadingStatus.ON_HOLD))
        LibraryView.Dropped -> others.copy(readingStatuses = setOf(LibraryReadingStatus.DROPPED))
        LibraryView.NotStarted -> others.copy(readingStatuses = setOf(LibraryReadingStatus.NOT_STARTED))
        LibraryView.OnThisDevice -> others.copy(fileLocations = setOf(LibraryFileLocation.LOCAL))
        is LibraryView.Library -> others.copy(libraries = setOf(view.id))
    }
}

/** How many of [items] each view holds, whatever else is filtered: the numbers in the heading's menu. */
fun countLibraryViews(
    items: List<ReadableItem>,
    downloadedRemoteItemIds: Set<String>,
    readingStatusProvider: (ReadableItem) -> LibraryReadingStatus?,
): Map<LibraryView, Int> {
    val tally = LibraryViewTally()
    items.forEach { item ->
        tally.add(item.facetLibraries, item.fileLocation(downloadedRemoteItemIds), readingStatusProvider(item))
    }
    return tally.counts()
}

internal class LibraryViewTally {
    private val byLibrary = HashMap<String, Int>()
    private var total = 0
    private var inProgress = 0
    private var onHold = 0
    private var dropped = 0
    private var notStarted = 0
    private var onThisDevice = 0

    fun add(libraryIds: List<String>, location: LibraryFileLocation, status: LibraryReadingStatus?) {
        total++
        libraryIds.forEach { byLibrary.merge(it, 1, Int::plus) }
        when (status) {
            LibraryReadingStatus.IN_PROGRESS -> inProgress++
            LibraryReadingStatus.NOT_STARTED -> notStarted++
            LibraryReadingStatus.ON_HOLD -> onHold++
            LibraryReadingStatus.DROPPED -> dropped++
            LibraryReadingStatus.FINISHED, null -> Unit
        }
        if (location == LibraryFileLocation.LOCAL) onThisDevice++
    }

    fun counts(): Map<LibraryView, Int> = buildMap {
        put(LibraryView.All, total)
        put(LibraryView.InProgress, inProgress)
        put(LibraryView.OnHold, onHold)
        put(LibraryView.Dropped, dropped)
        put(LibraryView.NotStarted, notStarted)
        put(LibraryView.OnThisDevice, onThisDevice)
        byLibrary.toSortedMap().forEach { (id, count) -> put(LibraryView.Library(id), count) }
    }
}

private val SourceType.offersSetAside: Boolean
    get() = this == SourceType.BOOKORBIT || this == SourceType.GRIMMORY

private val SourceType.offersOnThisDevice: Boolean
    get() = profile.downloadFormats.isNotEmpty()

private val SourceType.offersLibraryViews: Boolean
    get() = SourceCapability.LIBRARY_LIST in profile.capabilities

private fun LibraryFilterState.without(panel: LibraryFilterPanel): LibraryFilterState =
    visibleInPanels(LibraryFilterPanel.entries - panel)
