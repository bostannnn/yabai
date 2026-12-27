package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.mutableStateMapOf
import androidx.compose.runtime.saveable.listSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.staticCompositionLocalOf
import com.example.unifiedreader.core.model.LibraryFileLocation
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView

/**
 * What each library showed when its pile's button opened In progress, so that Back returns there. The app keeps it above
 * its screens: a library's page is gone while a series, a book or another tab is open. A search that sets the filters
 * aside for a while changes nothing here, only the reader's own picks do.
 */
@Stable
class LibraryPileReturn internal constructor(left: Map<SourceType, LibraryViewPicks>) {
    constructor() : this(emptyMap())

    private val left = mutableStateMapOf<SourceType, LibraryViewPicks>().apply { putAll(left) }

    internal fun opened(source: SourceType, from: LibraryFilterState) {
        left[source] = LibraryViewPicks(from)
    }

    /** The reader changed the filters. In progress, picked in any other way than with the button, has no way back. */
    fun picked(source: SourceType, before: LibraryFilterState, now: LibraryFilterState) {
        val stays = now.showsInProgress(source) && (before.showsInProgress(source) || left[source] == LibraryViewPicks(before))
        if (!stays) left.remove(source)
    }

    /** Where Back goes from [now]: the view that was left, with the other filters as they are. */
    internal fun before(source: SourceType, now: LibraryFilterState): LibraryFilterState? = left[source]?.let { picks ->
        now.copy(readingStatuses = picks.statuses, fileLocations = picks.locations, libraries = picks.libraries)
    }

    companion object {
        internal val Saver = listSaver<LibraryPileReturn, List<String>>(
            save = { state -> state.left.flatMap { (source, picks) -> picks.save(source) } },
            restore = { saved -> LibraryPileReturn(saved.chunked(SavedLists).associate(LibraryViewPicks::restore)) },
        )
    }
}

/** The picks that a view of the library stands for, and that another view replaces. */
internal data class LibraryViewPicks(
    val statuses: Set<LibraryReadingStatus>,
    val locations: Set<LibraryFileLocation>,
    val libraries: Set<String>,
) {
    constructor(filters: LibraryFilterState) : this(filters.readingStatuses, filters.fileLocations, filters.libraries)

    fun save(source: SourceType): List<List<String>> = listOf(
        arrayListOf(source.name),
        ArrayList(statuses.map { it.name }),
        ArrayList(locations.map { it.name }),
        ArrayList(libraries),
    )

    companion object {
        fun restore(saved: List<List<String>>): Pair<SourceType, LibraryViewPicks> {
            val (source, statuses, locations) = saved
            return SourceType.valueOf(source.single()) to LibraryViewPicks(
                statuses.mapTo(mutableSetOf(), LibraryReadingStatus::valueOf),
                locations.mapTo(mutableSetOf(), LibraryFileLocation::valueOf),
                saved.last().toSet(),
            )
        }
    }
}

internal fun LibraryFilterState.showsInProgress(source: SourceType): Boolean = libraryView(source) == LibraryView.InProgress

val LocalLibraryPileReturn = staticCompositionLocalOf<LibraryPileReturn?> { null }

@Composable
fun rememberLibraryPileReturn(): LibraryPileReturn = rememberSaveable(saver = LibraryPileReturn.Saver) { LibraryPileReturn() }

private const val SavedLists = 4
