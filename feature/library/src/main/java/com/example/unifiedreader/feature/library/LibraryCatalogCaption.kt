package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopReadingProgressBar
import com.example.unifiedreader.ui.components.appOverhang
import com.example.unifiedreader.ui.theme.LocalLoopColors

private val TrackHeight = 3.dp
private const val PercentMaxLength = 4
private val CaptionGap = 2.dp
private val MenuReach = 7.dp

/** A fixed-width jacket and its caption share the same horizontal bounds at every density. */
@Composable
internal fun CatalogCaption(
    title: String?,
    byline: String?,
    progress: String?,
    fraction: Float?,
    style: LibraryCaptionStyle,
    variant: LibraryCoverImageVariant,
    menuContent: (@Composable () -> Unit)?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
) {
    if (style == LibraryCaptionStyle.ReadingShelfCompact) {
        CompactShelfProgress(progress, fraction)
        return
    }
    val shelf = style != LibraryCaptionStyle.Grid
    val small = !shelf && variant == LibraryCoverImageVariant.Grid
    val largeText = LocalDensity.current.fontScale >= LibraryLargeFontScale
    // The ⋯ stands beside the title; a narrow tile gives the title its whole width and keeps it on the line below.
    val titleMenu = menuContent.takeIf { title != null && !small }
    Column(Modifier.fillMaxWidth()) {
        CaptionTrack(style, fraction, title != null)
        if (title != null) {
            CaptionTitle(title, shelf, small, titleMenu, onClick, onLongClick)
        }
        CaptionDetails(
            byline = byline.takeIf { title != null && it != title },
            progress = progress,
            stacked = shelf || small || captionNeedsRow(largeText, progress),
            largeText = largeText,
            alignment = captionAlignment(shelf),
            menuContent = menuContent.takeIf { titleMenu == null },
        )
    }
}

private fun captionAlignment(shelf: Boolean) = if (shelf) TextAlign.Center else TextAlign.Start

@Composable
private fun CaptionTitle(
    title: String,
    shelf: Boolean,
    small: Boolean,
    menuContent: (@Composable () -> Unit)?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
) {
    val reserveTwoLines = !shelf && !small && !isLibraryCompactWindow()
    Row(Modifier.fillMaxWidth().padding(top = AppLayout.headingGap)) {
        Text(
            text = title,
            modifier = Modifier.libraryCoverClickable(null, onClick, onLongClick).weight(1f),
            textAlign = captionAlignment(shelf),
            style = catalogTitleStyle(title, shelf, small),
            color = LocalLoopColors.current.onBackground,
            minLines = if (reserveTwoLines) 2 else 1,
            maxLines = if (LocalDensity.current.fontScale >= LibraryLargeFontScale) 3 else 2,
            overflow = TextOverflow.Ellipsis,
        )
        if (menuContent != null) TileMenu(menuContent)
    }
}

/** The ⋯ with its dots on the cover's edge; the room it takes up is the dots' own. */
@Composable
private fun TileMenu(menuContent: @Composable () -> Unit) {
    Box(Modifier.appOverhang(end = MenuReach)) { menuContent() }
}

@Composable
private fun CompactShelfProgress(label: String?, fraction: Float?) {
    if (label == null && fraction == null) return
    val style = MaterialTheme.typography.labelMedium.copy(
        fontSize = 12.sp, lineHeight = 17.sp, fontWeight = FontWeight.Bold, fontFeatureSettings = "tnum",
    )
    val inline = label == null || LocalDensity.current.fontScale <= 1.15f && label.length <= PercentMaxLength
    Column(Modifier.fillMaxWidth()) {
        if (!inline && fraction != null) {
            LoopReadingProgressBar(fraction, Modifier.fillMaxWidth().padding(top = CaptionGap))
        }
        Row(
            Modifier.fillMaxWidth().padding(top = AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap, Alignment.CenterHorizontally),
        ) {
            if (inline && fraction != null) LoopReadingProgressBar(fraction, Modifier.weight(1f))
            if (label != null) {
                Text(label, style = style, color = LocalLoopColors.current.action, maxLines = 2,
                    textAlign = TextAlign.Center, overflow = TextOverflow.Ellipsis)
            }
        }
    }
}

// Short percentages can share an author line. Page, issue and next-in-series labels need the width.
private fun captionNeedsRow(largeText: Boolean, label: String?): Boolean =
    largeText || (label?.length ?: 0) > PercentMaxLength

@Composable
private fun CaptionTrack(style: LibraryCaptionStyle, fraction: Float?, hasTitle: Boolean) {
    if (style == LibraryCaptionStyle.ReadingShelf) return
    if (fraction != null) {
        LoopReadingProgressBar(
            fraction = fraction,
            modifier = Modifier.fillMaxWidth().padding(top = CaptionGap),
        )
    } else if (hasTitle) {
        Spacer(Modifier.height(TrackHeight + CaptionGap))
    }
}

private fun catalogTitleStyle(title: String, shelf: Boolean, small: Boolean): TextStyle {
    val (size, line) = if (small) 16.sp to 18.sp else if (shelf) 18.sp to 20.sp else 19.sp to 21.sp
    return AppBookType.title(title).copy(fontSize = size, lineHeight = line)
}

@Composable
private fun CaptionDetails(
    byline: String?,
    progress: String?,
    stacked: Boolean,
    largeText: Boolean,
    alignment: TextAlign,
    menuContent: (@Composable () -> Unit)?,
) {
    val colors = LocalLoopColors.current
    val caption = MaterialTheme.typography.bodySmall.copy(
        fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.Medium, letterSpacing = (-0.2).sp,
    )
    Column(Modifier.fillMaxWidth()) {
        if (stacked && byline != null) {
            Text(
                text = byline,
                modifier = Modifier.fillMaxWidth().padding(top = CaptionGap),
                textAlign = alignment,
                style = caption,
                color = colors.muted,
                maxLines = if (largeText) 2 else 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Row(
            Modifier.fillMaxWidth().padding(top = CaptionGap),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(3.dp),
        ) {
            if (!stacked && byline != null) {
                Text(
                    text = byline, modifier = Modifier.weight(1f), style = caption,
                    color = colors.muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
            if (progress != null) {
                Text(
                    text = progress,
                    modifier = if (stacked || byline == null) Modifier.weight(1f) else Modifier,
                    style = caption.copy(fontWeight = FontWeight.Bold, fontSize = 12.sp, fontFeatureSettings = "tnum"),
                    color = colors.action,
                    textAlign = alignment,
                    maxLines = if (largeText) 3 else 2,
                    overflow = TextOverflow.Ellipsis,
                )
            } else if (menuContent != null) {
                Spacer(Modifier.weight(1f))
            }
            menuContent?.let { TileMenu(it) }
        }
    }
}
