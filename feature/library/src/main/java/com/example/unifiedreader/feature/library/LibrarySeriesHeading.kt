package com.example.unifiedreader.feature.library

import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopCatalogCommand
import com.example.unifiedreader.ui.components.LoopCatalogCommands
import com.example.unifiedreader.ui.components.LoopIconButtonSize
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The name of the series with its count, and under it which issue is next and how many wait. */
@Composable
internal fun SeriesTitle(heading: LibraryGridHeading, read: LibrarySeriesRead?, modifier: Modifier = Modifier) {
    Column(modifier) {
        SeriesHeading(heading)
        if (read != null) SeriesLine(read)
    }
}

@Composable
private fun SeriesLine(read: LibrarySeriesRead, modifier: Modifier = Modifier) {
    Text(
        read.line, modifier, color = LocalLoopColors.current.muted,
        style = MaterialTheme.typography.bodySmall.copy(
            fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold, letterSpacing = (-0.2).sp, fontFeatureSettings = "tnum",
        ),
        maxLines = 1, overflow = TextOverflow.Ellipsis,
    )
}

/** What a series offers in the heading of a wide window: reading its next issue, and downloading what is left. */
@Composable
internal fun SeriesCommands(page: LibrarySeriesPage, download: LibraryPileCommand?) {
    page.read?.let { read ->
        val colors = LocalLoopColors.current
        AppButton(
            onClick = { page.onRead(read.item) },
            modifier = Modifier.widthIn(max = ReadWidth),
            colors = AppButtonDefaults.filledColors(containerColor = colors.onBackground, contentColor = colors.background),
            contentPadding = AppButtonDefaults.commandPadding,
            minHeight = LoopIconButtonSize.Command.surface,
        ) {
            Icon(AppIcons.MenuBook, null, Modifier.padding(end = AppLayout.headingGap).size(CommandIcon))
            Text(read.action, fontSize = 14.sp, fontWeight = FontWeight.Bold, maxLines = 1, overflow = TextOverflow.Ellipsis)
        }
    }
    if (download != null) SeriesDownload(download, download.label)
}

/** The download as it stands on paper; without anything to press it only says how it is. */
@Composable
private fun SeriesDownload(command: LibraryPileCommand, text: String?, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val press = command.press
    val says = modifier.semantics(mergeDescendants = true) { contentDescription = command.label }
    val face: @Composable RowScope.() -> Unit = {
        Icon(command.icon, null, Modifier.size(CommandIcon), tint = if (press == null) colors.muted else colors.onBackground)
        if (text != null) {
            Text(
                text, Modifier.clearAndSetSemantics {}, color = if (press == null) colors.muted else colors.onBackground,
                fontSize = 14.sp, letterSpacing = (-0.25).sp, fontWeight = FontWeight(680), maxLines = 1,
            )
        }
    }
    if (press == null) {
        Row(
            says.heightIn(min = TabletCommandHeight).padding(horizontal = AppLayout.headingGap),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically,
            content = face,
        )
    } else {
        LoopCatalogCommands(filter = { LoopCatalogCommand(onClick = press, modifier = says, content = face) }, order = null)
    }
}

/**
 * The top of a series on a phone. The bar has no place over the sheet, so its Back and its menu are here, and all of it
 * goes with the list. A search under way takes the title's place.
 */
@Composable
internal fun PhoneSeriesHeading(
    page: LibrarySeriesPage,
    heading: LibraryGridHeading,
    tools: TabletLibraryTools,
    download: LibraryPileCommand?,
    commands: @Composable () -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        LibrarySheetRow(
            tools, leading = tools.back, extra = { if (download != null) SeriesDownload(download, download.compact) }, inSeries = true,
        ) {
            SeriesHeading(heading)
        }
        Row(
            Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(Modifier.weight(1f)) {
                if (tools.isSearching) SeriesHeading(heading) else page.read?.let { SeriesLine(it) }
            }
            commands()
        }
    }
}

/** What stands in the app's bar elsewhere, as a row on the sheet: [name], or the search under way, and the tools. */
@Composable
internal fun LibrarySheetRow(
    tools: TabletLibraryTools,
    modifier: Modifier = Modifier,
    leading: @Composable () -> Unit = {},
    extra: @Composable () -> Unit = {},
    inSeries: Boolean = false,
    name: @Composable () -> Unit,
) {
    Row(modifier.fillMaxWidth().heightIn(min = TabletCommandHeight), verticalAlignment = Alignment.CenterVertically) {
        // The bar for picked books is a little lower than its circle.
        Box(Modifier.graphicsLayer { alpha = if (tools.isPicking) 0f else 1f }.asleep(tools.isPicking)) { leading() }
        Box(Modifier.weight(1f).padding(end = AppLayout.headingGap).asleep(tools.isPicking)) {
            if (tools.isSearching) tools.field() else name()
        }
        // While books are picked, the bar for them lies over this.
        if (tools.isPicking) return@Row
        if (!tools.isSearching) {
            extra()
            // The dock has Search. Beside the rail, and on a phone on its side, nothing else does.
            if (LocalLibraryDockInset.current == 0.dp) tools.search(false, false)
        }
        tools.actions(inSeries)
    }
}

// A book without a number is read by its title, which may be long: Back and the other commands keep their room.
private val ReadWidth = 280.dp
private val CommandIcon = 18.dp

/** What lies under the bar for picked books takes no touch and is not read out while that bar is there. */
private fun Modifier.asleep(on: Boolean): Modifier = if (!on) this else clearAndSetSemantics {}.pointerInput(Unit) {
    awaitPointerEventScope {
        while (true) awaitPointerEvent(PointerEventPass.Initial).changes.forEach { it.consume() }
    }
}
