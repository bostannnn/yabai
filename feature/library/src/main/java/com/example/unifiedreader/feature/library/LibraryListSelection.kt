package com.example.unifiedreader.feature.library

import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.ReadableItem

// Only the active Add books session supplies selection across library pages.
val LocalLibraryListSelection = compositionLocalOf<LibraryListSelection?> { null }

/**
 * One Add books session. A cover's default comes from the list even when the cover arrives
 * on a later page. Keep only explicit differences, including books no longer in the grid.
 */
class LibraryListSelection(private val original: Set<String>) {
    private var additions by mutableStateOf<Map<String, ReadableItem>>(emptyMap())
    private var removals by mutableStateOf<Map<String, ReadableItem>>(emptyMap())

    val added: List<ReadableItem> get() = additions.values.toList()
    val removed: List<ReadableItem> get() = removals.values.toList()
    val selectedCount: Int get() = original.size + additions.size - removals.size
    val hasChanges: Boolean get() = additions.isNotEmpty() || removals.isNotEmpty()

    fun isSelected(id: String): Boolean = if (id in original) id !in removals else id in additions

    fun toggle(item: ReadableItem) {
        if (item.id in original) {
            removals = removals.toggling(item)
        } else {
            additions = additions.toggling(item)
        }
    }

    fun selectAll(items: List<ReadableItem>) {
        val picked = items.associateBy(ReadableItem::id)
        removals = removals - picked.keys
        additions = additions + picked.filterKeys { it !in original }
    }

    private fun Map<String, ReadableItem>.toggling(item: ReadableItem) =
        if (item.id in this) this - item.id else this + (item.id to item)
}
