package com.example.unifiedreader.feature.library

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.theme.AppMotion

@Composable
internal fun GridCoverCard(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    rating: LibraryRatingBadgeState?,
    isDownloaded: Boolean,
    fadeRead: Boolean,
    outOfReach: Boolean = false,
    imageVariant: LibraryCoverImageVariant,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    // A series tile (Kavita): its issue count draws the stack (a comic's pile) and fills the meta line.
    seriesIssueCount: Int? = null,
    // The tile's length while the grid is sorted by pages; it takes the meta line's place.
    lengthLabel: String? = null,
    title: String = itemPrimaryText(item),
    coverSize: LibraryCoverSize,
    isSelectionMode: Boolean = false,
    isSelected: Boolean = false,
    onClick: () -> Unit,
    onSelectionToggle: () -> Unit = {},
    onSelectionStart: (() -> Unit)? = null,
    menuContent: (@Composable () -> Unit)? = null,
    modifier: Modifier = Modifier,
) {
    val labels = gridLabels(coverSize, progress, lengthLabel, seriesIssueCount, rating)
    // A picked cover steps back a little inside an accent ring.
    val picked = isSelectionMode && isSelected
    val coverScale by animateFloatAsState(
        targetValue = if (picked) SelectedCoverScale else 1f,
        animationSpec = AppMotion.spatial(),
        label = "libraryGridCoverSelection",
    )
    // A book series shows two edges raised above its cover; a comic series lies as a pile under it.
    val isSeries = seriesIssueCount != null && seriesIssueCount > 1
    val comicPile = isSeries && item.isComic
    LibraryCoverActionCard(
        item = item,
        title = title,
        showTitle = coverSize.showsTitle,
        coverImageUrlProvider = coverImageUrlProvider,
        imageVariant = imageVariant,
        isDownloaded = false, // LibraryCoverMarks resolves status priority on grid jackets.
        isRead = progress?.isComplete == true,
        fadeRead = fadeRead,
        outOfReach = outOfReach,
        showReadBadge = false,
        onClick = if (isSelectionMode) onSelectionToggle else onClick,
        onLongClick = onSelectionStart.takeUnless { isSelectionMode },
        modifier = modifier.gridInteraction(
            item.id, isSelected.takeIf { isSelectionMode }, onSelectionToggle, onSelectionStart, labels.spokenProgress,
        ),
        coverModifier = Modifier
            .fillMaxWidth()
            .aspectRatio(LibraryCoverAspectRatio)
            .then(if (isSeries && !comicPile) Modifier.librarySeriesStack() else Modifier)
            .graphicsLayer {
                scaleX = coverScale
                scaleY = coverScale
            },
        captionStyle = LibraryCaptionStyle.Grid,
        supportingText = item.gridByline(imageVariant, title),
        trailingText = labels.metadata,
        progressFraction = progress?.tileBarFraction,
        reserveTrailingLine = true,
        menuContent = menuContent.takeUnless { isSelectionMode },
        coverPile = comicPile,
        emptyCoverContent = {
            LibraryCoverPlaceholder(
                item = item,
                reserveTopBadge = isSelectionMode,
                reserveBottomBadge = isDownloaded || seriesIssueCount != null,
            )
        },
        coverOverlay = {
            LibraryCoverMarks(
                item, rating = rating, selected = isSelected.takeIf { isSelectionMode },
                downloaded = isDownloaded, read = progress?.isComplete == true, issueCount = seriesIssueCount,
            )
        },
    )
}

private data class GridLabels(val metadata: String?, val spokenProgress: String?)

private fun gridLabels(
    coverSize: LibraryCoverSize,
    progress: ItemProgressSummary?,
    lengthLabel: String?,
    seriesIssueCount: Int?,
    rating: LibraryRatingBadgeState?,
): GridLabels {
    // Tiny and Small communicate progress with the bar alone. Keep the spoken value
    // and preserve labels with other information (page sorting, series or no bar).
    val barLabel = progress?.tileLabel?.takeIf {
        coverSize <= LibraryCoverSize.Small && progress.tileBarFraction != null && it.endsWith("%")
    }
    val progressLabel = progress?.tileLabel?.takeUnless { it == barLabel }
    val seriesLabel = seriesIssueCount?.let { count -> if (count == 1) "1 issue" else "$count issues" }
    val ratingLabel = rating?.mark?.takeIf { progress?.isComplete == true }
    val metaLabel = lengthLabel ?: listOfNotNull(seriesLabel, progressLabel, ratingLabel).joinToString(" · ").ifEmpty { null }
    return GridLabels(metaLabel, barLabel)
}

private fun ReadableItem.gridByline(variant: LibraryCoverImageVariant, title: String): String? =
    when (variant) {
        LibraryCoverImageVariant.GridLarge, LibraryCoverImageVariant.GridExtraLarge ->
            librarySecondaryText()?.takeUnless { it == title }
        else -> null
    }

private fun Modifier.gridInteraction(
    id: String,
    selection: Boolean?,
    onSelectionToggle: () -> Unit,
    onSelectionStart: (() -> Unit)?,
    spokenProgress: String?,
): Modifier = fillMaxWidth()
    .onPreviewKeyEvent { event ->
        val select = if (selection != null) onSelectionToggle else onSelectionStart
        if (event.key != Key.Spacebar || select == null) return@onPreviewKeyEvent false
        if (event.type == KeyEventType.KeyUp) select()
        true
    }
    .testTag("library-grid-card-$id")
    .then(if (spokenProgress != null) Modifier.semantics { stateDescription = spokenProgress } else Modifier)
    .then(if (selection != null) Modifier.semantics { selected = selection } else Modifier)

/** Draw inside the printed jacket, including on narrow, non-standard artwork, and at its foot: titles are at the top. */
@Composable
fun BoxScope.LibraryCoverMarks(
    item: ReadableItem,
    modifier: Modifier = Modifier,
    rating: LibraryRatingBadgeState? = null,
    selected: Boolean? = null,
    downloaded: Boolean = false,
    read: Boolean = false,
    issueCount: Int? = null,
) {
    Box(modifier.matchParentSize()) {
        LibraryReadStatusBadge(
            downloaded, read,
            modifier = Modifier.align(Alignment.BottomStart).padding(CoverMarkInset),
            rating = rating, issueCount = issueCount,
        )
        if (selected == null) return@Box
        val accent = LocalLoopColors.current.action
        val ring by animateColorAsState(
            targetValue = if (selected) accent else accent.copy(alpha = 0f),
            animationSpec = AppMotion.effects(),
            label = "libraryGridCoverRing",
        )
        val shape = if (item.isComic) AppCoverShape.comicShape else AppCoverShape.shape
        Box(Modifier.matchParentSize().border(SelectedCoverRingWidth, ring, shape))
        // The whole cover toggles. The check only shows the state.
        AppRoundCheck(
            checked = selected,
            size = 30.dp,
            ringColor = Color.White.copy(alpha = 0.92f),
            ringBackdrop = Color.Black.copy(alpha = 0.4f),
            modifier = Modifier.align(Alignment.TopEnd).padding(SelectionInset),
        )
    }
}

private val SelectionInset = 9.dp
private const val SelectedCoverScale = 0.94f
private val SelectedCoverRingWidth = 3.dp
