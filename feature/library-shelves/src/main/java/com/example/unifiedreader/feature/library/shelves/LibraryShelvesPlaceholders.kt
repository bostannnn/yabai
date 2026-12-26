package com.example.unifiedreader.feature.library.shelves

import com.example.unifiedreader.ui.components.AppCoverShape
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.library.LibraryCoverAspectRatio
import com.example.unifiedreader.feature.library.LibraryReadingCardDefaults
import com.example.unifiedreader.ui.components.appSkeletonPulse
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

internal const val LibraryShelvesSlotPlaceholderTag = "library-shelves-slot-placeholder"

@Composable
internal fun ShelfPreviewPlaceholderRow(
    coverWidth: Dp,
    spacing: Dp,
    modifier: Modifier = Modifier,
) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    val presentation = UnifiedReaderThemeTokens.presentation
    Row(
        modifier = modifier.appSkeletonPulse(),
        horizontalArrangement = Arrangement.spacedBy(spacing),
    ) {
        repeat(PaneColumns) {
            // Same footprint as a loaded ShelfPreviewCard: a bare cover tile.
            Column(
                modifier = Modifier.width(coverWidth),
                verticalArrangement = Arrangement.spacedBy(PlaceholderCoverToTextGap),
            ) {
                Box(
                    modifier = Modifier
                        .fillMaxWidth()
                        .aspectRatio(LibraryCoverAspectRatio)
                        .clip(RoundedCornerShape(presentation.coverCornerRadius))
                        .background(semanticColors.surfaceOverlay),
                )
                Box(
                    modifier = Modifier
                        .width(94.dp)
                        .height(12.dp)
                        .clip(RoundedCornerShape(presentation.coverCornerRadius))
                        .background(semanticColors.surfaceOverlay),
                )
                Box(
                    modifier = Modifier
                        .padding(top = 2.dp)
                        .width(84.dp)
                        .height(10.dp)
                        .clip(RoundedCornerShape(presentation.coverCornerRadius))
                        .background(semanticColors.surfaceOverlay),
                )
            }
        }
    }
}

/**
 * The shelves zone while it loads, in the shape it will take: the reading card's footprint and
 * the tabs over a row of cover tiles, stacked as [LibraryShelvesZone] lays them.
 */
@Composable
internal fun LibraryShelvesSlotPlaceholder(
    modifier: Modifier = Modifier,
) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    BoxWithConstraints(
        modifier = modifier
            .fillMaxWidth()
            .testTag(LibraryShelvesSlotPlaceholderTag),
    ) {
        val coverWidth = shelfCoverWidth(maxWidth)
        val band = @Composable { bandModifier: Modifier ->
            Column(modifier = bandModifier) {
                Row(
                    modifier = Modifier.appSkeletonPulse(),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                ) {
                    listOf(118.dp, 92.dp, 96.dp).forEach { width ->
                        Box(
                            modifier = Modifier
                                .width(width)
                                .height(34.dp)
                                .clip(RoundedCornerShape(17.dp))
                                .background(semanticColors.surfaceOverlay),
                        )
                    }
                }
                ShelfPreviewPlaceholderRow(
                    coverWidth = coverWidth,
                    spacing = ShelfCoverSpacing,
                    modifier = Modifier.padding(top = ShelfRowGap),
                )
            }
        }
        Column(verticalArrangement = Arrangement.spacedBy(StackedSpacing)) {
            CardSkeleton(Modifier.fillMaxWidth().height(LoopCardHeight).padding(LibraryReadingCardDefaults.padding))
            band(Modifier.fillMaxWidth())
        }
    }
}

@Composable
private fun CardSkeleton(modifier: Modifier = Modifier) {
    val semanticColors = UnifiedReaderThemeTokens.colors
    Row(
        modifier = modifier.appSkeletonPulse(),
        horizontalArrangement = Arrangement.spacedBy(LibraryReadingCardDefaults.coverGap),
    ) {
        Column(modifier = Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(CardSkeletonLineGap)) {
            listOf(CardSkeletonTitleWidth, CardSkeletonLineWidth).forEach { width ->
                Box(
                    modifier = Modifier
                        .width(width)
                        .height(CardSkeletonLineHeight)
                        .clip(RoundedCornerShape(CardSkeletonLineHeight / 2))
                        .background(semanticColors.surfaceOverlay),
                )
            }
        }
        Box(
            modifier = Modifier
                .fillMaxHeight()
                .aspectRatio(LibraryCoverAspectRatio, matchHeightConstraintsFirst = true)
                .clip(AppCoverShape.shape)
                .background(semanticColors.surfaceRaised),
        )
    }
}

private val PlaceholderCoverToTextGap = 12.dp
private val CardSkeletonLineGap = 10.dp
private val CardSkeletonLineHeight = 18.dp
private val CardSkeletonTitleWidth = 180.dp
private val CardSkeletonLineWidth = 120.dp

private val LoopCardHeight = 228.dp
