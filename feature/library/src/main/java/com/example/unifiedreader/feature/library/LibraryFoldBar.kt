package com.example.unifiedreader.feature.library

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.scrollable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.luminance
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.semantics.toggleableState
import androidx.compose.ui.state.ToggleableState
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.loopReadingGlass
import com.example.unifiedreader.ui.components.pileRamp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * The folded header: the title beside the small cover, and how far you are. It lies above the list, on the same
 * colour, and leaves its end to the app's tools ([LibraryFoldTools]). Dragging it moves the list like the list itself.
 */
@Composable
internal fun LibraryFoldBar(page: LibraryFoldPage, modifier: Modifier = Modifier) {
    val fold = page.fold
    val leading = page.metrics.leadingRoom
    Box(
        modifier.fillMaxWidth().height(LibraryFoldBar).scrollable(
            fold.grid, Orientation.Vertical, enabled = !fold.held, reverseDirection = true, flingBehavior = page.fling,
        ),
    ) {
        val reading = page.reading
        if (reading.books.isEmpty()) return@Box
        Box(
            Modifier.padding(start = leading + BarWordsStart, end = LibraryFoldToolsWidth)
                .fillMaxHeight().widthIn(max = WidestBarWords).fillMaxWidth()
                .graphicsLayer {
                    alpha = pileRamp(fold.pose, BarWordsCome, BarWordsThere) * fold.presence()
                    translationY = (1f - pileRamp(fold.pose, BarWordsRise, 1f)) * BarWordsTravel.toPx()
                    compositingStrategy = CompositingStrategy.ModulateAlpha
                }
                .clearAndSetSemantics {},
            contentAlignment = Alignment.CenterStart,
        ) {
            reading.near().forEach { index ->
                key(index) { BarWords(reading.words[index], Modifier.sweptWith(reading.pile, index, BarWordsSweep)) }
            }
        }
        if (fold.isUp && !fold.held) {
            val words = reading.words[reading.pile.settled.coerceIn(reading.words.indices)]
            Box(
                Modifier.padding(start = leading, end = LibraryFoldToolsWidth)
                    .fillMaxHeight().widthIn(max = BarWordsStart + WidestBarWords).fillMaxWidth()
                    .clip(ContinueShape)
                    .clickable(role = Role.Button, onClick = reading::readFront)
                    .semantics { contentDescription = "${words.action}: ${words.spoken}" },
            )
        }
    }
}

@Composable
private fun BarWords(words: LibraryPileWords, modifier: Modifier = Modifier) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(BarLineGap)) {
        Text(
            words.title,
            style = MaterialTheme.typography.titleSmall.copy(
                color = LocalLoopColors.current.coverInk, fontWeight = FontWeight(780), fontSize = 15.5.sp, lineHeight = 18.5.sp,
                letterSpacing = (-0.6).sp,
            ),
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        PileProgress(words, Modifier.widthIn(max = BarLineWidth).fillMaxWidth().height(BarLineHeight))
    }
}

/**
 * What the app's bar has to know of the library under it. While the books lie there, the bar has no surface of its own:
 * it stands on their colour, in white, and changes with the list.
 */
@Stable
class LibraryFoldTools internal constructor(
    internal val fold: LibraryFoldState,
    private val current: () -> LibraryPileCommand?,
) {
    val isUp: Boolean get() = fold.isUp
    internal val command: LibraryPileCommand? get() = current()
}

/** One action over the covers. A null action only reports a status. */
internal class LibraryPileCommand(
    val icon: ImageVector,
    val label: String,
    val compact: String?,
    val description: String = label,
    val selected: Boolean? = null,
    val press: (() -> Unit)? = null,
)

/** The library on screen, once it is there: with books behind its list ([tools]) or without. */
internal class LibraryHome(val tools: LibraryFoldTools?, val onColour: Boolean)

/** Tells the app's bar what lies under it: the books behind the list, or [beside] it. */
@Composable
internal fun BindLibraryHome(page: LibraryFoldPage?, beside: Boolean, command: LibraryPileCommand?) {
    val header = LocalHeader.current ?: return
    val fold = page?.fold
    val current by rememberUpdatedState(command)
    val tools = remember(fold) { fold?.let { LibraryFoldTools(it) { current } } }
    DisposableEffect(header, tools, beside) {
        val home = LibraryHome(tools, onColour = beside || tools != null)
        header.home = home
        onDispose { if (header.home === home) header.home = null }
    }
}

/** Whether a library has come up under the app's bar. Before that the bar can't know what it will stand on. */
@Composable
fun libraryHomeIsThere(): Boolean = LocalHeader.current?.let { it.home != null } ?: true

/** Whether the colour of the book in front lies under the status bar: the clock on it is white. */
@Composable
fun libraryStandsOnColour(): Boolean = LocalHeader.current?.home?.onColour == true

/** Set while the books you are reading lie behind the library's list. */
@Composable
fun libraryFoldTools(): LibraryFoldTools? = LocalHeader.current?.home?.tools

/** The library's name: it makes room for the small title. */
fun Modifier.libraryFoldName(tools: LibraryFoldTools?): Modifier = if (tools == null) this else graphicsLayer {
    alpha = 1f - pileRamp(tools.fold.pose, NameLeaves, NameGone)
    compositingStrategy = CompositingStrategy.ModulateAlpha
}.then(if (tools.isUp) Modifier.clearAndSetSemantics {} else Modifier)

/** The app's bar over the books: as high as the folded header, without a surface. */
@Composable
fun LibraryFoldToolbar(modifier: Modifier = Modifier, content: @Composable RowScope.() -> Unit) {
    Row(
        modifier.fillMaxWidth().heightIn(min = LibraryFoldBar).padding(start = AppLayout.inset, end = ToolsEnd),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

/**
 * The button with the number of books in progress, which shows them in the list. Where the dock with its Search
 * hides, [search] takes its place while the list is up; [searchToo] shows it all the time, where there is no dock.
 */
@Composable
fun LibraryFoldCommand(tools: LibraryFoldTools, searchToo: Boolean, modifier: Modifier = Modifier, search: @Composable () -> Unit) {
    val up = tools.isUp
    val command = tools.command
    Row(modifier, verticalAlignment = Alignment.CenterVertically) {
        if (command != null && !up) LibraryPileButton(command, Modifier.padding(end = ToolsGap).libraryFoldName(tools))
        if (up || searchToo) {
            Box(Modifier.graphicsLayer {
                alpha = if (searchToo) 1f else pileRamp(tools.fold.pose, NameGone, SearchThere)
                compositingStrategy = CompositingStrategy.ModulateAlpha
            }) { search() }
        }
    }
}

@Composable
internal fun LibraryPileButton(command: LibraryPileCommand, modifier: Modifier = Modifier, wide: Boolean = false) {
    val colors = LocalLoopColors.current
    val selected = command.selected == true
    val text = if (wide) command.label else command.compact
    val ink = when {
        !selected -> colors.coverInk
        // The button is filled with white, in High Contrast with the theme's own ink.
        colors.highContrast || colors.background.luminance() < HalfLight -> colors.background
        else -> colors.onBackground
    }
    Row(
        modifier.height(InProgressHeight).clip(CircleShape)
            .then(
                when {
                    selected -> Modifier.background(colors.coverInk, CircleShape)
                    colors.highContrast -> Modifier.border(1.dp, ink, CircleShape)
                    else -> Modifier.loopReadingGlass()
                },
            )
            .then(command.press?.let { Modifier.clickable(role = Role.Button, onClick = it) } ?: Modifier)
            .semantics(mergeDescendants = true) {
                contentDescription = command.description
                if (command.selected != null) {
                    stateDescription = command.compact.orEmpty()
                    toggleableState = if (selected) ToggleableState.On else ToggleableState.Off
                }
            }
            .padding(start = InProgressStart, end = InProgressEnd),
        horizontalArrangement = Arrangement.spacedBy(InProgressGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Icon(command.icon, null, Modifier.size(InProgressIcon), tint = ink)
        if (text != null) Text(
            text,
            Modifier.clearAndSetSemantics {}, color = ink,
            fontSize = 15.sp, fontWeight = FontWeight(780), letterSpacing = (-0.3).sp, maxLines = 1,
        )
    }
}

/** Room for the app's three buttons at the end of the bar. */
private val LibraryFoldToolsWidth = 160.dp
private val ContinueShape = CircleShape
internal val FoldBackRoom = 52.dp
private const val HalfLight = 0.5f
private val BarWordsStart = 66.dp
private val WidestBarWords = 360.dp
private val BarLineWidth = 150.dp
private val BarLineHeight = 3.dp
private val BarLineGap = 7.dp
private val BarWordsTravel = 16.dp
private val BarWordsSweep = 40.dp
private const val BarWordsCome = 0.62f
private const val BarWordsThere = 0.96f
private const val BarWordsRise = 0.55f

private const val NameLeaves = 0.2f
private const val NameGone = 0.5f
private const val SearchThere = 0.8f
private val ToolsEnd = 12.dp
private val ToolsGap = 4.dp
private val InProgressHeight = 40.dp
private val InProgressIcon = 20.dp
private val InProgressStart = 11.dp
private val InProgressEnd = 14.dp
private val InProgressGap = 7.dp
