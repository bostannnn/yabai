package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem

/** Leave the recorded jacket visible until the large image is ready. */
@Composable
internal fun LibraryFilmCover(
    item: ReadableItem,
    url: String?,
    variant: LibraryCoverImageVariant,
    modifier: Modifier = Modifier,
) {
    Box(modifier) {
        if (!url.isNullOrBlank()) {
            BucketedCoverImage(item.id, url, {}, null, variant, Modifier.fillMaxSize())
        } else if (item.coverUrl.isNullOrBlank()) {
            LibraryCoverPlaceholder(item, reserveTopBadge = false)
        }
    }
}
