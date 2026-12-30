package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.BoxScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onVisibilityChanged
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType

/** The only jacket renderer. Grid cells share their viewport's stagger, including the issues under a pile. */
@Composable
fun BookCover(
    item: ReadableItem,
    modifier: Modifier = Modifier,
    imageVariant: LibraryCoverImageVariant = LibraryCoverImageVariant.Grid,
    isDownloaded: Boolean = false,
    isRead: Boolean = false,
    fadeRead: Boolean = false,
    downloadBadgeBottomInset: Dp = 0.dp,
    showReadBadge: Boolean = true,
    reserveTopBadge: Boolean = isRead || isDownloaded,
    reserveBottomBadge: Boolean = false,
    pile: Boolean = false,
    pileToStart: Boolean = false,
    stack: LibrarySeriesStack? = null,
    viewport: BookCoverViewport? = null,
    // The opening animation already holds a recording of the shaped jacket underneath.
    film: Boolean = false,
    jacketOverlay: (@Composable BoxScope.() -> Unit)? = null,
    emptyCoverContent: (@Composable BoxScope.() -> Unit)? = null,
) {
    val policy = LocalBookCoverPolicy.current
    val visibility = rememberCoverVisibility(item, imageVariant, stack, viewport)
    val jacket = remember(item.id) { LibraryJacketIdentity(item.id) }
    key(jacket.of(stack?.front?.id)) {
        val frontUrl = stack?.frontCoverUrl(item, imageVariant)
        val url = frontUrl ?: policy.cachedUrl(item, imageVariant)
        val slot = modifier.then(visibility)
        if (film) {
            LibraryFilmCover(item, url, imageVariant, slot)
        } else {
            val placeholder: @Composable BoxScope.() -> Unit = emptyCoverContent ?: {
                LibraryCoverPlaceholder(item, reserveTopBadge, reserveBottomBadge = reserveBottomBadge)
            }
            DrawBookCover(
                item = item,
                coverUrl = url,
                modifier = slot,
                isDownloaded = isDownloaded,
                isRead = isRead,
                fadeRead = fadeRead,
                downloadBadgeBottomInset = downloadBadgeBottomInset,
                imageVariant = imageVariant,
                showReadBadge = showReadBadge,
                pile = pile,
                pileToStart = pileToStart,
                pileIssues = stack?.issuePainters().orEmpty(),
                jacketOverlay = jacketOverlay,
                emptyCoverContent = placeholder,
            )
        }
    }
}

@Composable
private fun rememberCoverVisibility(
    item: ReadableItem,
    variant: LibraryCoverImageVariant,
    stack: LibrarySeriesStack?,
    viewport: BookCoverViewport?,
): Modifier {
    if (item.sourceType == SourceType.LOCAL) return Modifier
    val policy = LocalBookCoverPolicy.current
    val generation = LocalLibraryCoverGeneration.current
    var visible by remember { mutableStateOf(false) }
    val signal = viewport?.signalFor(item.id)
    if (signal != null || (viewport == null && visible)) {
        LaunchedEffect(
            policy, generation, signal, item.sourceType, item.id, item.coverUrl, item.remoteId,
            item.remoteFileId, item.remoteFileType, variant, stack,
        ) {
            // Let a fleeting non-grid slot leave composition before scheduling any IO.
            if (viewport == null) withFrameNanos { }
            policy.requestMissing(item, variant)
            if (stack != null) {
                policy.requestMissing(stack.front, variant)
                stack.behind.forEach { policy.requestMissing(it, UnderCoverVariant) }
            }
        }
    }
    return if (viewport != null) Modifier else remember {
        Modifier.onVisibilityChanged(minFractionVisible = VisibleCoverFraction) { visible = it }
    }
}

private const val VisibleCoverFraction = 0.01f
