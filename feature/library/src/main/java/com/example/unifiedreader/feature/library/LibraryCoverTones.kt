package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.loopCoverTones

/**
 * The deep colour of [item]'s cover, the same as behind the book on the library's pile: slate until the cover is
 * read, and the drawn jacket's own colour where there is no cover.
 */
@Composable
fun rememberLibraryCoverTones(
    item: ReadableItem,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
): LoopCoverTones = key(LocalLibraryCoverGeneration.current) {
    val cover = rememberLibraryCoverSwatches(item, coverImageUrlProvider)
    remember(cover, item) { loopCoverTones(cover.swatches ?: if (cover.loading) null else generatedJacketSwatches(item)) }
}
