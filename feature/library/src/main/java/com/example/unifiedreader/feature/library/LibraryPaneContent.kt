package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import com.example.unifiedreader.core.model.ReadableItem

/** What the pane needs of the library around it. */
@Immutable
internal class LibraryPaneContent(
    val reading: LibraryPiledBooks,
    val command: LibraryPileCommand?,
    /** Books are being picked in the list: the pane stays where it is, faded, and takes no touches. */
    val setAside: Boolean,
    val coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    val onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
) {
    val invitation get() = "No books available"
}
