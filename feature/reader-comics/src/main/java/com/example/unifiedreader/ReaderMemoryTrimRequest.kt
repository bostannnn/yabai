package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem

enum class ReaderMemoryTrimMode {
    DropPreviewsAndDistantPages,
    ClearAll,
}

data class ReaderMemoryTrimRequest(
    val mode: ReaderMemoryTrimMode,
    val retention: ReaderPageCacheRetention? = null,
) {
    companion object {
        val ClearAll = ReaderMemoryTrimRequest(
            mode = ReaderMemoryTrimMode.ClearAll,
        )

        fun dropPreviewsAndDistantPages(
            retention: ReaderPageCacheRetention?,
        ): ReaderMemoryTrimRequest = ReaderMemoryTrimRequest(
            mode = ReaderMemoryTrimMode.DropPreviewsAndDistantPages,
            retention = retention,
        )
    }
}

data class ReaderPageCacheRetention(
    val item: ReadableItem,
    val pageIds: Set<String>,
) {
    val itemId: String = item.id

    init {
        require(itemId.isNotBlank()) { "itemId must not be blank" }
    }
}
