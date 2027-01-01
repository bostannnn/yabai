package com.example.unifiedreader.feature.library

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.State
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.input.key.Key
import androidx.compose.ui.input.key.KeyEventType
import androidx.compose.ui.input.key.key
import androidx.compose.ui.input.key.onPreviewKeyEvent
import androidx.compose.ui.input.key.type
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.seriesCountLabel
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.volumeNumber
import com.example.unifiedreader.feature.reader.preferences.ComicReadingDirection
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun GridCoverCard(
    item: ReadableItem,
    progress: ItemProgressSummary?,
    rating: LibraryRatingBadgeState?,
    isDownloaded: Boolean,
    fadeRead: Boolean,
    outOfReach: Boolean = false,
    imageVariant: LibraryCoverImageVariant,
    stack: LibrarySeriesStack?,
    seriesReadingDirectionFor: (ReadableItem) -> ComicReadingDirection?,
    // A series tile (Kavita): its issue count draws the stack (a comic's pile) and fills the meta line.
    seriesIssueCount: Int? = null,
    // The tile's length while the grid is sorted by pages; it takes the meta line's place.
    lengthLabel: String? = null,
    // The issue of a series to read next says so in place of its own progress.
    mark: String? = null,
    title: String = item.gridTitle(false, false),
    coverSize: LibraryCoverSize,
    isSelectionMode: Boolean = false,
    isSelected: Boolean = false,
    onClick: () -> Unit,
    onSelectionToggle: () -> Unit = {},
    onSelectionStart: (() -> Unit)? = null,
    menuContent: (@Composable () -> Unit)? = null,
    modifier: Modifier = Modifier,
    viewport: BookCoverViewport? = null,
    status: LibraryReadingStatus? = null,
) {
    val state = item.shownReadingStatus(status ?: progress?.readingStatus() ?: item.setAside ?: LibraryReadingStatus.NOT_STARTED)
    val labels = state.gridLabels(coverSize, progress, lengthLabel, item.seriesCountLabel(), rating)
    // A picked cover steps back a little inside an accent ring.
    val picked = isSelectionMode && isSelected
    val coverScale = animateFloatAsState(
        targetValue = if (picked) SelectedCoverScale else 1f,
        animationSpec = AppMotion.spatial(),
        label = "libraryGridCoverSelection",
    )
    // A book series shows two edges raised above its cover; a comic series lies as a pile under it.
    val isSeries = seriesIssueCount != null && seriesIssueCount > 1
    val comicPile = isSeries && item.isComicSeries
    LibraryCoverActionCard(
        item = item,
        title = title,
        showTitle = coverSize.showsTitle,
        viewport = viewport,
        imageVariant = imageVariant,
        isDownloaded = false, // LibraryCoverMarks resolves status priority on grid jackets.
        isRead = state == LibraryReadingStatus.FINISHED,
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
            .scaledBy(coverScale),
        captionStyle = LibraryCaptionStyle.Grid,
        supportingText = item.gridByline(imageVariant, title),
        trailingText = mark ?: labels.metadata,
        marked = mark != null,
        progressFraction = progress?.tileBarFraction,
        reserveTrailingLine = true,
        menuContent = menuContent.takeUnless { isSelectionMode },
        coverPile = comicPile,
        pileToStart = comicPile && seriesReadingDirectionFor(item) == ComicReadingDirection.RTL,
        stack = stack,
        reserveTopBadge = isSelectionMode,
        reserveBottomBadge = true,
        coverOverlay = {
            LibraryCoverMarks(
                item, rating = rating, selected = isSelected.takeIf { isSelectionMode },
                downloaded = isDownloaded, status = state, seriesCount = labels.countOnCover,
            )
        },
    )
}

internal fun ReadableItem.gridTitle(preferIssueLabels: Boolean, includeSeries: Boolean): String = when {
    preferIssueLabels && includeSeries -> itemMixedIssueBrowsePrimaryText(this)
    preferIssueLabels -> itemSeriesBrowsePrimaryText(this)
    sourceType.profile.seriesGrouping?.globalSeriesIds == true && !isSeriesContainer() -> itemMixedIssueBrowsePrimaryText(this)
    else -> itemPrimaryText(this)
}

/** [countOnCover] only without a caption: a comic prints its number where that badge lies. */
internal data class GridLabels(val metadata: String?, val spokenProgress: String?, val countOnCover: String?)

internal fun LibraryReadingStatus.gridLabels(
    coverSize: LibraryCoverSize,
    progress: ItemProgressSummary?,
    lengthLabel: String?,
    seriesCount: String?,
    rating: LibraryRatingBadgeState?,
): GridLabels {
    // Tiny and Small communicate progress with the bar alone. Keep the spoken value
    // and preserve labels with other information (page sorting, series or no bar).
    val barLabel = progress?.tileLabel?.takeIf {
        coverSize <= LibraryCoverSize.Small && progress.tileBarFraction != null && it.endsWith("%")
    }
    val progressLabel = progress?.tileLabel?.takeUnless { it == barLabel }
    val ratingLabel = rating?.mark?.takeIf { this == LibraryReadingStatus.FINISHED }
    val stateLabel = caption(ratingLabel)
    val metaLabel = lengthLabel ?: listOfNotNull(seriesCount, stateLabel, progressLabel, ratingLabel).joinToString(" · ").ifEmpty { null }
    return GridLabels(metaLabel, barLabel, countOnCover = seriesCount.takeUnless { coverSize.showsTitle })
}

private fun LibraryReadingStatus.caption(score: String?): String? = when (this) {
    LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED -> label
    LibraryReadingStatus.FINISHED -> label.takeIf { score == null }
    else -> null
}

internal fun ReadableItem.gridByline(variant: LibraryCoverImageVariant, title: String): String? =
    when (variant) {
        LibraryCoverImageVariant.GridLarge, LibraryCoverImageVariant.GridExtraLarge ->
            librarySecondaryText()?.takeUnless { line ->
                line == title || line == seriesCountLabel() || repeatsNumber(title, line)
            }
        else -> null
    }

/** "Neon Ronin 12" under "Issue 12" says nothing new; under "Neon Ronin" it does. */
internal fun ReadableItem.repeatsNumber(title: String, issueTitle: String): Boolean {
    val metadata = comicMetadata?.takeIf { title != itemPrimaryText(this) } ?: return false
    val number = metadata.volumeNumber() ?: metadata.issueNumber
    return issueTitle.withoutSeriesPrefix(metadata.series?.trim()).withoutIssueNumberPrefix(number).isBlank()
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
    status: LibraryReadingStatus,
    modifier: Modifier = Modifier,
    rating: LibraryRatingBadgeState? = null,
    selected: Boolean? = null,
    downloaded: Boolean = false,
    seriesCount: String? = null,
) {
    Box(modifier.matchParentSize()) {
        ReadingCoverMark(
            status, seriesCount, downloaded && !item.isLocalImport, rating,
            Modifier.align(Alignment.BottomStart).padding(CoverMarkInset),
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

/** Read while drawing, so a cover that grows or shrinks is not composed again on every frame. */
private fun Modifier.scaledBy(scale: State<Float>): Modifier = graphicsLayer {
    scaleX = scale.value
    scaleY = scale.value
}
