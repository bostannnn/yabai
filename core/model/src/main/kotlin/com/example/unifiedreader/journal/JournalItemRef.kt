package com.example.unifiedreader.journal

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType

data class JournalItemRef(
    val itemId: String,
    val sourceType: SourceType,
    val libraryId: String,
    val itemTitle: String,
    val itemPrimaryText: String? = null,
    val itemSecondaryText: String? = null,
    val coverUrl: String?,
    val itemKind: ReadableItemKind,
    val format: FormatType,
    val editRating: Boolean = true,
    val editReview: Boolean = true,
) {
    val displayTitle: String
        get() = itemPrimaryText?.takeIf(String::isNotBlank) ?: itemTitle

    val displaySubtitle: String?
        get() = itemSecondaryText?.takeIf(String::isNotBlank)
            ?.takeUnless { it == displayTitle }
}
