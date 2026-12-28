package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.Modifier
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
    val host: LibraryPaneHost? = null,
) {
    val invitation get() = "No books available"

    fun presence(): Float = host?.presence?.invoke() ?: 1f
    fun coversWindow(): Boolean = host?.coversWindow?.invoke() ?: true
    fun hasDetails(item: ReadableItem): Boolean = host?.hasDetails?.invoke(item) ?: true
}

/** A page with its own pane preference and entrance motion. */
internal class LibraryPaneHost(
    val hidden: Boolean,
    val onHiddenChange: (Boolean) -> Unit,
    val sheet: Modifier = Modifier,
    val hasDetails: (ReadableItem) -> Boolean = { true },
    val presence: () -> Float = { 1f },
    /** The page has come up to the edges of the window. */
    val coversWindow: () -> Boolean = { true },
) {
    val savedWidth: LibraryWidth get() = if (hidden) LibraryWidth.Strip else LibraryWidth.Pane

    /** Rail and Full belong only to this visit. Keep the saved pane choice underneath them. */
    fun sync(position: LibraryListPosition) {
        if (position.width == LibraryWidth.Pane || position.width == LibraryWidth.Strip) position.choose(savedWidth)
    }

    fun choose(position: LibraryListPosition, width: LibraryWidth) {
        position.choose(width)
        if (width != savedWidth && (width == LibraryWidth.Pane || width == LibraryWidth.Strip)) {
            onHiddenChange(width == LibraryWidth.Strip)
        }
    }

    fun paneAction(position: LibraryListPosition): ReadingPaneAction {
        val next = when (position.width) {
            LibraryWidth.Pane -> LibraryWidth.Strip
            LibraryWidth.Strip -> LibraryWidth.Pane
            LibraryWidth.Rail, LibraryWidth.Full -> savedWidth
        }
        val paneHidden = position.width != LibraryWidth.Pane
        return ReadingPaneAction(hidden = paneHidden, showStrip = paneHidden && next == LibraryWidth.Strip) {
            choose(position, next)
        }
    }
}
