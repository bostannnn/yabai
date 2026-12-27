package com.example.unifiedreader.feature.library.covers

import androidx.compose.runtime.MutableState
import androidx.compose.runtime.mutableStateOf
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class VisibleLibraryCoverRegistry @Inject constructor() {
    private val entries = mutableMapOf<VisibleLibraryCoverKey, VisibleLibraryCoverEntry>()
    private var viewportScrolling = false

    fun presentedUriFor(
        itemId: String,
        variant: LibraryCoverVariant,
        coverIdentity: String? = null,
    ): String? {
        val entry = watchedEntryFor(itemId, variant, coverIdentity)
        return entry.resolvedUri.value ?: entry.displayedUri
    }

    fun resolvedUriFor(
        itemId: String,
        variant: LibraryCoverVariant,
        coverIdentity: String? = null,
    ): String? = watchedEntryFor(itemId, variant, coverIdentity).resolvedUri.value

    fun rememberDisplayedFallbackUri(
        itemId: String,
        variant: LibraryCoverVariant,
        uri: String,
        coverIdentity: String? = null,
    ) {
        val entry = entryFor(itemId, variant, coverIdentity)
        if (entry.resolvedUri.value != null) return
        entry.displayedUri = uri
    }

    fun promoteResolvedUriImmediately(
        itemId: String,
        variant: LibraryCoverVariant,
        uri: String,
        coverIdentity: String? = null,
    ) {
        entryFor(itemId, variant, coverIdentity).promoteResolvedUri(uri)
    }

    fun promoteResolvedUriWhenViewportIdle(
        itemId: String,
        variant: LibraryCoverVariant,
        uri: String,
        coverIdentity: String? = null,
    ) {
        val entry = entryFor(itemId, variant, coverIdentity)
        if (viewportScrolling && entry.presentedUri != uri) {
            entry.pendingResolvedUri = uri
            return
        }
        entry.promoteResolvedUri(uri)
    }

    fun onViewportScrollingChanged(
        isScrolling: Boolean,
    ) {
        if (viewportScrolling == isScrolling) return
        viewportScrolling = isScrolling
        if (isScrolling) return
        entries.values.forEach { entry ->
            val pendingResolvedUri = entry.pendingResolvedUri ?: return@forEach
            entry.promoteResolvedUri(pendingResolvedUri)
        }
    }

    /**
     * Forgets an item's covers. A card on screen that has no picture yet is told to look again: it watches the
     * forgotten entry and would never see the picture that arrives in the new one. A card with a picture keeps it,
     * so a catalog sync doesn't blink.
     */
    fun remove(
        itemId: String,
    ) = removeAll(setOf(itemId))

    fun removeAll(itemIds: Set<String>) {
        if (itemIds.isEmpty()) return
        val iterator = entries.entries.iterator()
        while (iterator.hasNext()) {
            val (key, entry) = iterator.next()
            if (key.itemId !in itemIds) continue
            iterator.remove()
            if (entry.resolvedUri.value == null) entry.forgotten.value = true
        }
    }

    /** The entry for a cover being drawn: reading [VisibleLibraryCoverEntry.forgotten] is what redraws the card. */
    private fun watchedEntryFor(
        itemId: String,
        variant: LibraryCoverVariant,
        coverIdentity: String?,
    ): VisibleLibraryCoverEntry {
        val entry = entryFor(itemId, variant, coverIdentity)
        return if (entry.forgotten.value) entryFor(itemId, variant, coverIdentity) else entry
    }

    private fun entryFor(
        itemId: String,
        variant: LibraryCoverVariant,
        coverIdentity: String?,
    ): VisibleLibraryCoverEntry = entries.getOrPut(VisibleLibraryCoverKey(itemId, variant, coverIdentity)) {
        VisibleLibraryCoverEntry(
            resolvedUri = mutableStateOf(null),
        )
    }
}

private data class VisibleLibraryCoverKey(
    val itemId: String,
    val variant: LibraryCoverVariant,
    val coverIdentity: String?,
)

private data class VisibleLibraryCoverEntry(
    val resolvedUri: MutableState<String?>,
    val forgotten: MutableState<Boolean> = mutableStateOf(false),
    var displayedUri: String? = null,
    var pendingResolvedUri: String? = null,
) {
    val presentedUri: String?
        get() = resolvedUri.value ?: displayedUri

    fun promoteResolvedUri(
        uri: String,
    ) {
        if (resolvedUri.value != uri) {
            resolvedUri.value = uri
        }
        displayedUri = uri
        pendingResolvedUri = null
    }
}
