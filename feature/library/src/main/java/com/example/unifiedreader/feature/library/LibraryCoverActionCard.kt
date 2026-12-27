package com.example.unifiedreader.feature.library

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.LocalIndication
import androidx.compose.foundation.basicMarquee
import androidx.compose.foundation.clickable
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.appPressScale
import com.example.unifiedreader.ui.theme.AppMotion

@Composable
@OptIn(ExperimentalFoundationApi::class)
fun LibraryCoverActionCard(
    item: ReadableItem,
    title: String,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String?,
    imageVariant: LibraryCoverImageVariant,
    isDownloaded: Boolean,
    isRead: Boolean,
    fadeRead: Boolean = false,
    // It can't be opened until its server answers (LibraryItemActionContext.isOutOfReach).
    outOfReach: Boolean = false,
    showReadBadge: Boolean = true,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)? = null,
    modifier: Modifier = Modifier,
    coverModifier: Modifier = Modifier.fillMaxWidth(),
    titleStyle: TextStyle = MaterialTheme.typography.labelMedium,
    titleColor: Color = MaterialTheme.colorScheme.onSurface,
    // Tiny covers: no title line, the cover names the book to TalkBack instead.
    showTitle: Boolean = true,
    supportingText: String? = null,
    supportingStyle: TextStyle = MaterialTheme.typography.bodySmall,
    supportingColor: Color = MaterialTheme.colorScheme.onSurfaceVariant,
    trailingText: String? = null,
    marked: Boolean = false,
    // Keeps the meta line's room when there is no meta, so every tile in a row is as tall.
    reserveTrailingLine: Boolean = false,
    trailingStyle: TextStyle = MaterialTheme.typography.labelSmall,
    trailingColor: Color = MaterialTheme.colorScheme.onSurfaceVariant,
    metadataTopPadding: Dp = 6.dp,
    metadataVerticalSpacing: Dp = 3.dp,
    menuContent: (@Composable () -> Unit)? = null,
    captionStyle: LibraryCaptionStyle = LibraryCaptionStyle.Standard,
    progressFraction: Float? = null,
    // A comic series: its issues lie under the cover (LibraryCover's pile).
    coverPile: Boolean = false,
    pileToStart: Boolean = false,
    stack: LibrarySeriesStack? = null,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit = { _, _ -> },
    coverOverlay: (@Composable BoxScope.() -> Unit)? = null,
    emptyCoverContent: (@Composable BoxScope.() -> Unit)? = null,
) {
    // Pressing the cover shrinks it a little.
    val coverInteractionSource = remember { MutableInteractionSource() }
    val jacket = rememberCardJacket(item.id, captionStyle, stack)
    val captionTitle = title.takeIf { showTitle }
    val catalog = captionStyle != LibraryCaptionStyle.Standard
    val presence by animateFloatAsState(if (outOfReach) OutOfReachAlpha else 1f, AppMotion.effects(), label = "outOfReach")
    val spoken = coverStateDescription(outOfReach, stack?.front)
    Column(modifier = modifier.fillMaxWidth()) {
        Box(
            modifier = Modifier
                .fillMaxWidth()
                .graphicsLayer { alpha = presence }
                .then(if (spoken != null) Modifier.semantics { stateDescription = spoken } else Modifier)
                .appPressScale(coverInteractionSource)
                .libraryCoverClickable(coverInteractionSource, onClick = onClick, onLongClick = onLongClick)
                .then(
                    if (captionTitle != null && !item.coverUrl.isNullOrBlank()) Modifier
                    else Modifier.semantics { contentDescription = title },
                ),
        ) {
            ResolvedLibraryCover(
                item = item,
                coverImageUrlProvider = coverImageUrlProvider,
                isDownloaded = isDownloaded,
                isRead = isRead,
                fadeRead = fadeRead,
                imageVariant = imageVariant,
                modifier = coverModifier.then(jacket.modifier),
                showReadBadge = showReadBadge,
                pile = coverPile,
                pileToStart = pileToStart,
                stack = stack,
                onCoverVisible = onCoverVisible,
                jacketOverlay = coverOverlay.takeIf { catalog },
                emptyCoverContent = emptyCoverContent ?: catalogPlaceholder(item, catalog, isRead || isDownloaded),
            )
            if (!catalog) coverOverlay?.invoke(this)
        }
        CompositionLocalProvider(LocalBookJacket provides jacket) {
            if (catalog) {
                CatalogCaption(
                    title = captionTitle,
                    onClick = onClick, onLongClick = onLongClick,
                    byline = supportingText,
                    progress = trailingText,
                    marked = marked,
                    fraction = progressFraction,
                    variant = imageVariant,
                    menuContent = menuContent,
                )
            } else {
                StandardCaption(
                    title, onClick, onLongClick, showTitle, titleStyle, titleColor,
                    supportingText, supportingStyle, supportingColor, trailingText, trailingStyle, trailingColor,
                    metadataTopPadding, metadataVerticalSpacing, reserveTrailingLine, menuContent,
                )
            }
        }
    }
}

@Composable
private fun rememberCardJacket(id: String, style: LibraryCaptionStyle, stack: LibrarySeriesStack?): BookJacket {
    val jacket = rememberBookJacket(id, "cover", stack)
    if (style == LibraryCaptionStyle.Grid) LocalLibrarySpread.current?.places?.Register(jacket.place)
    return jacket
}

internal fun coverStateDescription(outOfReach: Boolean, front: ReadableItem?): String? {
    val reach = if (outOfReach) "Not on this device" else null
    if (front == null) return reach
    val issue = itemSeriesBrowsePrimaryText(front).substringBefore(" - ")
    return listOfNotNull(reach, "next: $issue").joinToString(", ")
}

private fun catalogPlaceholder(
    item: ReadableItem,
    catalog: Boolean,
    reserveBadge: Boolean,
): (@Composable BoxScope.() -> Unit)? = if (catalog) {
    { LibraryCoverPlaceholder(item, reserveTopBadge = reserveBadge) }
} else null

@Composable
private fun StandardCaption(
    title: String,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
    showTitle: Boolean,
    titleStyle: TextStyle,
    titleColor: Color,
    supportingText: String?,
    supportingStyle: TextStyle,
    supportingColor: Color,
    trailingText: String?,
    trailingStyle: TextStyle,
    trailingColor: Color,
    metadataTopPadding: Dp,
    metadataVerticalSpacing: Dp,
    reserveTrailingLine: Boolean,
    menuContent: (@Composable () -> Unit)?,
) {
    val titleLineHeight = with(LocalDensity.current) { (if (showTitle) titleStyle else trailingStyle).lineHeight.toDp() }
    Row(
        modifier = Modifier
            .fillMaxWidth()
            .padding(top = metadataTopPadding),
        verticalAlignment = Alignment.Top,
    ) {
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(metadataVerticalSpacing),
        ) {
            if (showTitle) {
                Text(
                    text = title,
                    modifier = Modifier.libraryCoverClickable(null, onClick, onLongClick).then(title.marqueeModifier()),
                    style = AppBookType.title(title, titleStyle),
                    color = titleColor,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            supportingText?.let {
                Text(
                    text = it,
                    style = supportingStyle,
                    color = supportingColor,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            }
            if (trailingText != null) {
                Text(
                    text = trailingText,
                    style = trailingStyle,
                    color = trailingColor,
                    maxLines = 1,
                    overflow = TextOverflow.Ellipsis,
                )
            } else if (reserveTrailingLine) {
                Spacer(modifier = Modifier.height(with(LocalDensity.current) { trailingStyle.lineHeight.toDp() }))
            }
        }
        Box(modifier = Modifier.offset(y = (titleLineHeight - LibraryCardMenuSize) / 2)) {
            if (menuContent != null) {
                menuContent()
            } else {
                Spacer(modifier = Modifier.size(LibraryCardMenuSize))
            }
        }
    }
}

@OptIn(ExperimentalFoundationApi::class)
private fun String.marqueeModifier(): Modifier =
    if (length >= LibraryCardTitleMarqueeMinLength) {
        // Bounded on purpose: an endless marquee keeps the idle library redrawing every frame.
        Modifier.basicMarquee(iterations = LibraryCardTitleMarqueeIterations)
    } else {
        Modifier
    }

@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun Modifier.libraryCoverClickable(
    interactionSource: MutableInteractionSource?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
): Modifier = if (onLongClick == null) {
    clickable(
        interactionSource = interactionSource,
        indication = LocalIndication.current,
        onClick = onClick,
    )
} else {
    combinedClickable(
        interactionSource = interactionSource,
        indication = LocalIndication.current,
        onClick = onClick,
        onLongClick = onLongClick,
    )
}

private const val LibraryCardTitleMarqueeMinLength = 32

private val LibraryCardMenuSize = 32.dp

private const val LibraryCardTitleMarqueeIterations = 1

private const val OutOfReachAlpha = 0.6f
