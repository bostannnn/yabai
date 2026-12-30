package com.example.unifiedreader.feature.library

import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem

/** Check the actual issue offered, even when its series has members in several libraries. */
internal fun LibraryView.Library?.includes(item: ReadableItem): Boolean = this == null || item.libraryId == id
