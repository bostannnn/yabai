package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem

/** Leave the recorded jacket visible until the large image is ready. */
@Composable
fun LibraryFilmCover(
    item: ReadableItem,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    modifier: Modifier = Modifier,
) {
    val variant = LibraryCoverImageVariant.GridLarge
    val url = coverImageUrlProvider(item, variant)
    LaunchedEffect(item.id, url, onCoverVisible) { onCoverVisible(item, variant) }
    Box(modifier) {
        if (!url.isNullOrBlank()) {
            BucketedCoverImage(item.id, url, {}, null, variant, Modifier.fillMaxSize())
        } else if (item.coverUrl.isNullOrBlank()) {
            LibraryCoverPlaceholder(item, reserveTopBadge = false)
        }
    }
}
