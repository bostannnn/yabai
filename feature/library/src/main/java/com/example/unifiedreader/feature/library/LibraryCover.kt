package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import com.example.unifiedreader.ui.components.loopCoverDepth
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import coil.compose.AsyncImage
import androidx.compose.ui.geometry.isSpecified
import java.util.concurrent.ConcurrentHashMap
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.foundation.layout.aspectRatio
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.isGeneratedComicVolumeTitle
import com.example.unifiedreader.core.model.libraryDisplayLabel
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppCoverShape.comicPile
import com.example.unifiedreader.ui.components.AppCoverShape.coverSpine
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

@Composable
fun LibraryCover(
    item: ReadableItem,
    coverUrl: String? = item.coverUrl,
    isDownloaded: Boolean = false,
    isRead: Boolean = false,
    fadeRead: Boolean = false,
    downloadBadgeBottomInset: Dp = 0.dp,
    imageVariant: LibraryCoverImageVariant = LibraryCoverImageVariant.Grid,
    modifier: Modifier = Modifier,
    // Off while selecting: the selection check takes the corner, and two checks read as one state.
    showReadBadge: Boolean = true,
    // A comic series: its issues lie under the cover, which gives up AppCoverShape.pileDepth for them.
    pile: Boolean = false,
    pileToStart: Boolean = false,
    pileIssues: List<Painter?> = emptyList(),
    jacketOverlay: (@Composable BoxScope.() -> Unit)? = null,
    emptyCoverContent: (@Composable BoxScope.() -> Unit)? = null,
) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    // A book is bound: the spine side squarer, a soft shadow, the spine shaded. A comic is a stapled issue.
    val comic = item.isComic
    val coverShape = if (comic) AppCoverShape.comicShape else AppCoverShape.shape
    val piled = pile && comic
    val imageUrl = coverUrl?.takeIf(String::isNotBlank)
    // As printed: the cover keeps its own proportions on the bottom of its slot, once its image says what they are.
    val asPrinted = LocalLibraryCoverAsPrinted.current && imageUrl != null
    var printedAspect by remember(imageUrl) { mutableStateOf(imageUrl?.let(LibraryCoverAspectRatios::get)) }
    val printedShape = printedAspect?.takeIf { asPrinted }

    Box(modifier = modifier, contentAlignment = Alignment.BottomCenter) {
        Box(
            modifier = Modifier
                .then(
                    if (piled) Modifier.pileSpace(pileToStart) else Modifier,
                )
                .then(
                    if (printedShape == null) {
                        Modifier.fillMaxSize()
                    } else {
                        Modifier.aspectRatio(printedShape, matchHeightConstraintsFirst = printedShape < LibraryCoverAspectRatio)
                    },
                )
                .then(
                    if (piled) {
                        Modifier.comicPile(gap = semanticColors.appBackground, issues = pileIssues, towardStart = pileToStart)
                    } else Modifier,
                )
                .loopCoverDepth(coverShape)
                .clip(coverShape)
                .background(semanticColors.surfaceRaised),
            contentAlignment = Alignment.Center,
        ) {
            CoverArtwork(
                item, imageUrl, imageVariant, isRead, isDownloaded, fadeRead, emptyCoverContent,
            ) { aspect -> printedAspect = aspect }
            jacketOverlay?.invoke(this)
            if (isDownloaded || (isRead && showReadBadge)) {
                LibraryReadStatusBadge(
                    downloaded = isDownloaded,
                    read = isRead,
                    modifier = if (isDownloaded && downloadBadgeBottomInset > 0.dp) {
                        Modifier.align(Alignment.BottomEnd)
                            .padding(end = CoverMarkInset, bottom = CoverMarkInset + downloadBadgeBottomInset)
                    } else {
                        Modifier.align(Alignment.TopStart).padding(CoverMarkInset)
                    },
                )
            }
        }
    }
}

private fun Modifier.pileSpace(toStart: Boolean): Modifier {
    val depth = AppCoverShape.pileDepth
    return if (toStart) padding(start = depth, bottom = depth) else padding(end = depth, bottom = depth)
}

@Composable
private fun CoverArtwork(
    item: ReadableItem,
    imageUrl: String?,
    imageVariant: LibraryCoverImageVariant,
    isRead: Boolean,
    isDownloaded: Boolean,
    fadeRead: Boolean,
    emptyCoverContent: (@Composable BoxScope.() -> Unit)?,
    onAspect: (Float) -> Unit,
) {
    Box(
        modifier = Modifier
            .fillMaxSize()
            .alpha(if (fadeRead && isRead) ReadCoverFadeAlpha else 1f)
            .then(if (item.isComic) Modifier else Modifier.coverSpine()),
        contentAlignment = Alignment.Center,
    ) {
        val placeholder: @Composable BoxScope.() -> Unit = emptyCoverContent ?: {
            LibraryCoverPlaceholder(
                item = item,
                reserveTopBadge = isRead || isDownloaded,
            )
        }
        if (imageUrl == null) {
            placeholder()
        } else {
            BucketedCoverImage(
                identityKey = item.id,
                imageUrl = imageUrl,
                pendingCover = placeholder,
                // Not Kavita's "Chapter v1" for a volume.
                contentDescription = item.title.takeUnless(::isGeneratedComicVolumeTitle) ?: item.libraryDisplayLabel(),
                variant = imageVariant,
                modifier = Modifier.fillMaxSize(),
                onAspectRatio = { aspect ->
                    LibraryCoverAspectRatios[imageUrl] = aspect
                    onAspect(aspect)
                },
            )
        }
    }
}

@Composable
fun ResolvedLibraryCover(
    item: ReadableItem,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    isDownloaded: Boolean = false,
    isRead: Boolean = false,
    fadeRead: Boolean = false,
    downloadBadgeBottomInset: Dp = 0.dp,
    imageVariant: LibraryCoverImageVariant = LibraryCoverImageVariant.Grid,
    modifier: Modifier = Modifier,
    showReadBadge: Boolean = true,
    pile: Boolean = false,
    pileToStart: Boolean = false,
    stack: LibrarySeriesStack? = null,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
    jacketOverlay: (@Composable BoxScope.() -> Unit)? = null,
    emptyCoverContent: (@Composable BoxScope.() -> Unit)? = null,
) {
    // The address and Coil's last picture belong to one issue: the next one never shows the cover of the one before.
    val jacket = remember(item.id) { LibraryJacketIdentity(item.id) }
    key(jacket.of(stack?.front?.id)) {
        val frontUrl = stack?.let { it.frontCoverUrl(item, imageVariant, coverImageUrlProvider, onCoverVisible) }
        LibraryCover(
            item = item,
            coverUrl = frontUrl ?: coverImageUrlProvider(item, imageVariant),
            isDownloaded = isDownloaded,
            isRead = isRead,
            fadeRead = fadeRead,
            downloadBadgeBottomInset = downloadBadgeBottomInset,
            imageVariant = imageVariant,
            modifier = modifier,
            showReadBadge = showReadBadge,
            pile = pile,
            pileToStart = pileToStart,
            pileIssues = stack?.issuePainters(coverImageUrlProvider).orEmpty(),
            jacketOverlay = jacketOverlay,
            emptyCoverContent = emptyCoverContent,
        )
    }
}

/** A comic (CBZ, CBR) rather than a book: no spine, its title in the app's face, a series as a pile. */
internal val ReadableItem.isComic: Boolean
    get() = kind == ReadableItemKind.COMIC

/**
 * Whether covers show as printed (each in its own proportions, on the bottom of its 2:3 slot) instead of cropped
 * to 2:3: the sort menu's Cover shape, provided once for every screen that draws library covers.
 */
val LocalLibraryCoverAsPrinted = staticCompositionLocalOf { false }

// Each cover image's own proportions, by its address, so a cover that comes back on screen keeps its shape
// from the first frame instead of starting at 2:3.
private val LibraryCoverAspectRatios = ConcurrentHashMap<String, Float>()

// A cover as printed stays within these (a strip or a square page would look like an error, not a book).
private const val MinPrintedAspect = 0.5f
private const val MaxPrintedAspect = 1f

private const val ReadCoverFadeAlpha = 0.42f

@Composable
internal fun BoxScope.BucketedCoverImage(
    identityKey: String,
    imageUrl: String,
    pendingCover: @Composable BoxScope.() -> Unit,
    contentDescription: String?,
    variant: LibraryCoverImageVariant,
    modifier: Modifier = Modifier,
    // The image's own width over height, once it has loaded (for covers as printed).
    onAspectRatio: ((Float) -> Unit)? = null,
) {
    val context = LocalContext.current
    val request = rememberLibraryCoverImageRequest(
        context = context,
        imageUrl = imageUrl,
        variant = variant,
    )
    var retainedPainter by remember(identityKey) { mutableStateOf<Painter?>(null) }

    // A cover URL can arrive before the first image has decoded. Keep the
    // generated jacket until Coil can display this book, including on failure.
    if (retainedPainter == null) pendingCover()
    AsyncImage(
        model = request,
        contentDescription = contentDescription,
        contentScale = ContentScale.Crop,
        placeholder = retainedPainter,
        error = retainedPainter,
        onSuccess = { state ->
            retainedPainter = state.painter
            val size = state.painter.intrinsicSize
            if (onAspectRatio != null && size.isSpecified && size.width > 0f && size.height > 0f) {
                onAspectRatio((size.width / size.height).coerceIn(MinPrintedAspect, MaxPrintedAspect))
            }
        },
        modifier = modifier,
    )
}
