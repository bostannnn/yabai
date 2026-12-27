package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem

/** What the pane needs of the library around it. */
@Immutable
internal class LibraryPaneContent(
    val reading: LibraryPiledBooks,
    val command: LibraryPileCommand?,
    private val state: LibraryPaneState,
    val coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    val onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    val host: LibraryPaneHost? = null,
) {
    val setAside get() = state.setAside
    val cover get() = state.cover
    val emptyTitle get() = if (host == null) NothingInProgress else reading.description
    val invitation get() = if (host == null) "Open any book to start" else "No books available"

    fun presence(): Float = host?.presence?.invoke() ?: 1f
    fun coversWindow(): Boolean = host?.coversWindow?.invoke() ?: true
    fun hasDetails(item: ReadableItem): Boolean = host?.hasDetails?.invoke(item) ?: true
}

/** What the list does with the books beside it. */
@Immutable
internal class LibraryPaneState(
    /** Books are being picked in the list: the pane stays where it is, faded, and takes no touches. */
    val setAside: Boolean,
    /** The way of the list over these books: a series, a search and a filter are the list alone. */
    val cover: LibrarySheetCover? = null,
)

/** A page with its own pane preference and entrance motion. */
internal class LibraryPaneHost(
    val hidden: Boolean,
    val onHiddenChange: (Boolean) -> Unit,
    val sheet: Modifier = Modifier,
    val hasDetails: (ReadableItem) -> Boolean = { true },
    val presence: () -> Float = { 1f },
    /** The page has come up to the edges of the window. */
    val coversWindow: () -> Boolean = { true },
)
