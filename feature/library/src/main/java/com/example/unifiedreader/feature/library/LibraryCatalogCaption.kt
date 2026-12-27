package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.Layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.constrainHeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuSize
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopReadingProgressBar
import com.example.unifiedreader.ui.components.appOverhang
import com.example.unifiedreader.ui.theme.LocalLoopColors

private val TrackHeight = 3.dp
private const val PercentMaxLength = 4
private val CaptionGap = 2.dp
private val MenuReach = 7.dp

private val DetailLine = 17.sp
private fun titleLine(small: Boolean) = if (small) 18.sp else 21.sp

/** The normal caption footprint. Round each part as the layout does, and let longer text grow past it. */
@Composable
internal fun gridCaptionHeight(small: Boolean, hasTitle: Boolean): Dp = with(LocalDensity.current) {
    val track = TrackHeight.roundToPx() + CaptionGap.roundToPx()
    val heading = if (hasTitle) AppLayout.headingGap.roundToPx() + titleLine(small).roundToPx() * 2 else 0
    // On narrow tiles the menu is below the title. On wide ones the byline can stand above the progress row.
    val details = if (small) LibraryItemMenuSize.roundToPx() else DetailLine.roundToPx()
    val extraGap = if (!small && fontScale >= LibraryLargeFontScale) CaptionGap.roundToPx() else 0
    (track + heading + CaptionGap.roundToPx() + details + extraGap).toDp()
}

/** A fixed-width jacket and its caption share the same horizontal bounds at every density. */
@Composable
internal fun CatalogCaption(
    title: String?,
    byline: String?,
    progress: String?,
    // The next issue of a series: its line has the accent's colour.
    marked: Boolean,
    fraction: Float?,
    variant: LibraryCoverImageVariant,
    menuContent: (@Composable () -> Unit)?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
) {
    val small = variant == LibraryCoverImageVariant.Grid
    val largeText = LocalDensity.current.fontScale >= LibraryLargeFontScale
    // The ⋯ stands beside the title; a narrow tile gives the title its whole width and keeps it on the line below.
    val titleMenu = menuContent.takeIf { title != null && !small }
    val details: @Composable () -> Unit = {
        CaptionDetails(
            byline = byline.takeIf { title != null && it != title },
            progress = progress,
            marked = marked,
            stacked = small || captionNeedsRow(largeText, progress),
            largeText = largeText,
            menuContent = menuContent.takeIf { titleMenu == null },
        )
    }
    Column(Modifier.fillMaxWidth().heightIn(min = gridCaptionHeight(small, title != null))) {
        CaptionTrack(fraction)
        if (title == null) details() else CaptionTitle(title, small, titleMenu, onClick, onLongClick, details)
    }
}

@Composable
private fun CaptionTitle(
    title: String,
    small: Boolean,
    menuContent: (@Composable () -> Unit)?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
    details: @Composable () -> Unit,
) {
    val style = catalogTitleStyle(title, small)
    Layout(
        modifier = Modifier.fillMaxWidth().padding(top = AppLayout.headingGap),
        content = {
            Text(
                text = title,
                modifier = Modifier.fillMaxWidth().libraryCoverClickable(null, onClick, onLongClick),
                style = style,
                color = LocalLoopColors.current.onBackground,
                maxLines = if (LocalDensity.current.fontScale >= LibraryLargeFontScale) 3 else 2,
                overflow = TextOverflow.Ellipsis,
            )
            details()
            if (menuContent != null) TileMenu(menuContent)
        },
    ) { children, constraints ->
        val room = constraints.copy(minWidth = 0, minHeight = 0)
        val menu = children.getOrNull(2)?.measure(room)
        val besideMenu = room.copy(maxWidth = (room.maxWidth - (menu?.width ?: 0)).coerceAtLeast(0))
        val heading = children[0].measure(besideMenu)
        val menuHeight = menu?.height ?: 0
        // The spare line lies under a short title, so what follows stands at one height in the whole row of covers. A third
        // line at large type still takes its full height.
        val title = maxOf(heading.height, style.lineHeight.roundToPx() * 2)
        val lines = children[1].measure(if (title < menuHeight) besideMenu else room)
        val height = maxOf(menuHeight, title + lines.height)
        layout(room.maxWidth, constraints.constrainHeight(height)) {
            heading.placeRelative(0, 0)
            lines.placeRelative(0, title)
            menu?.placeRelative(room.maxWidth - menu.width, 0)
        }
    }
}

/** The ⋯ with its dots on the cover's edge; the room it takes up is the dots' own. */
@Composable
private fun TileMenu(menuContent: @Composable () -> Unit) {
    Box(Modifier.appOverhang(end = MenuReach)) { menuContent() }
}

// Short percentages can share an author line. Page, issue and next-in-series labels need the width.
private fun captionNeedsRow(largeText: Boolean, label: String?): Boolean =
    largeText || (label?.length ?: 0) > PercentMaxLength

@Composable
private fun CaptionTrack(fraction: Float?) {
    if (fraction != null) {
        LoopReadingProgressBar(
            fraction = fraction,
            modifier = Modifier.fillMaxWidth().padding(top = CaptionGap),
        )
    } else {
        Spacer(Modifier.padding(top = CaptionGap).height(TrackHeight))
    }
}

private fun catalogTitleStyle(title: String, small: Boolean): TextStyle {
    return AppBookType.title(title).copy(fontSize = if (small) 16.sp else 19.sp, lineHeight = titleLine(small))
}

@Composable
private fun CaptionDetails(
    byline: String?,
    progress: String?,
    marked: Boolean,
    stacked: Boolean,
    largeText: Boolean,
    menuContent: (@Composable () -> Unit)?,
) {
    val colors = LocalLoopColors.current
    val caption = MaterialTheme.typography.bodySmall.copy(
        fontSize = 13.sp, lineHeight = DetailLine, fontWeight = FontWeight.Medium, letterSpacing = (-0.2).sp,
    )
    Column(Modifier.fillMaxWidth()) {
        if (stacked && byline != null) {
            Text(
                text = byline,
                modifier = Modifier.fillMaxWidth().padding(top = CaptionGap),
                style = caption,
                color = colors.muted,
                maxLines = if (largeText) 2 else 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
        Row(
            Modifier.fillMaxWidth().padding(top = CaptionGap),
            verticalAlignment = Alignment.CenterVertically,
            // The dots bring their own room.
            horizontalArrangement = Arrangement.spacedBy(if (stacked) 0.dp else 3.dp),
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
                    color = if (marked) colors.spot else colors.action,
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
