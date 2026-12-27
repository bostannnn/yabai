package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.border
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.layout.LayoutCoordinates
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextMotion
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpOffset
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.loopColors

/** What a folder says: the list's name, its count and place, and small marks before that line. */
@Immutable
class AppListFolderWords(val name: String, val line: String, val marks: List<AppListFolderMark> = emptyList())

/** A small sign on a folder and what TalkBack says for it: "Pinned". */
enum class AppListFolderMark(internal val icon: ImageVector, internal val spoken: String) {
    Pinned(AppIcons.Keep, "Pinned"),
    UpdatesItself(AppIcons.Tune, "Updates itself"),
}

/** Where a folder, its covers and its name are on the screen, for a page that grows out of them. */
@Stable
class AppFolderPlaces {
    var folder: LayoutCoordinates? = null
        internal set
    var name: LayoutCoordinates? = null
        internal set
    val covers = arrayOfNulls<LayoutCoordinates>(AppListFolderDefaults.Covers)

    /** How much of its words and covers the folder still shows itself while they fly; read while drawing. */
    var shown: () -> Float = { 1f }
}

/**
 * A list as a folder in a drawer: the deep colour of its first book ([tones]), its name and count, and up to three
 * of its covers fanned out. Without a colour the list is empty: a quiet surface with the outlines of three books.
 * A press lifts the covers out a little. [dim] is how dark it is under the folders lying on it, read while drawing.
 */
@Composable
fun AppListFolder(
    words: AppListFolderWords,
    tones: LoopCoverTones?,
    covers: Int,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    onLongClick: (() -> Unit)? = null,
    onLongClickLabel: String? = null,
    size: AppListFolderSize = AppListFolderDefaults.phone(),
    places: AppFolderPlaces? = null,
    dim: () -> Float = { 0f },
    cover: @Composable (index: Int, modifier: Modifier) -> Unit,
) {
    val interactions = remember { MutableInteractionSource() }
    Box(
        modifier.fillMaxWidth().height(size.height)
            .then(if (places == null) Modifier else Modifier.onPlaced { places.folder = it })
            .folderSurface(quiet = tones == null, dim = dim, interactions = interactions)
            .combinedClickable(
                interactionSource = interactions, indication = null, role = Role.Button,
                onClick = onClick, onLongClick = onLongClick, onLongClickLabel = onLongClickLabel,
            )
            .semantics(mergeDescendants = true) {},
    ) {
        if (tones != null) LoopCoverField(tones, Modifier.fillMaxSize())
        Box(Modifier.fillMaxSize().then(if (places == null) Modifier else Modifier.graphicsLayer { alpha = places.shown() })) {
            FolderWords(words, quiet = tones == null, size, places)
            FolderFan(covers.coerceAtMost(AppListFolderDefaults.Covers), size, interactions, places, cover)
        }
    }
}

@Composable
private fun FolderWords(words: AppListFolderWords, quiet: Boolean, size: AppListFolderSize, places: AppFolderPlaces?) {
    val colors = LocalLoopColors.current
    val ink = if (quiet) colors.muted else colors.coverSecondInk
    Column(
        Modifier.fillMaxWidth().padding(start = AppLayout.inset, top = NameTop, end = size.fanWidth + AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(LineGap),
    ) {
        Text(
            words.name,
            Modifier.then(if (places == null) Modifier else Modifier.onPlaced { places.name = it }),
            color = if (quiet) colors.onBackground else colors.coverInk,
            style = size.nameStyle, maxLines = 2, overflow = TextOverflow.Ellipsis,
        )
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(MarkGap)) {
            words.marks.forEach { mark -> Icon(mark.icon, mark.spoken, Modifier.size(MarkSize), tint = ink) }
            Text(
                words.line, color = ink, fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight(640),
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

/** The first cover lies in front at the end; the others look out from behind it, each a little lower and darker. */
@Composable
private fun BoxScope.FolderFan(
    covers: Int,
    size: AppListFolderSize,
    interactions: InteractionSource,
    places: AppFolderPlaces?,
    cover: @Composable (Int, Modifier) -> Unit,
) {
    val pressed by interactions.collectIsPressedAsState()
    val lift by animateFloatAsState(if (pressed) 1f else 0f, AppMotion.spatialFast(), label = "Folder covers")
    val colors = LocalLoopColors.current
    Box(
        Modifier.align(Alignment.TopEnd).padding(end = FanEnd, top = FanTop).clearAndSetSemantics {}
            .graphicsLayer { translationY = -lift * FanLift.toPx() },
    ) {
        for (index in (AppListFolderDefaults.Covers - 1) downTo 0) {
            val place = Modifier.align(Alignment.TopEnd).offset(x = -FanStep.x * index, y = FanStep.y * index)
                .size(size.cover, size.cover * CoverHeight)
            if (index < covers) {
                cover(
                    index,
                    place.then(if (places == null) Modifier else Modifier.onPlaced { places.covers[index] = it })
                        .shaded(AppListFolderDefaults.shade(index)),
                )
            } else if (covers == 0) {
                // Drawn from back to front, so each has to hide the one behind it.
                Box(place.clip(AppCoverShape.shape).drawBehind { drawRect(colors.raised) }.border(1.dp, colors.hair, AppCoverShape.shape))
            }
        }
    }
}

private fun Modifier.shaded(shade: Float): Modifier = if (shade <= 0f) this else drawWithContent {
    drawContent()
    val corner = AppCoverShape.edgeCorner.toPx()
    drawRoundRect(Color.Black.copy(alpha = shade), cornerRadius = CornerRadius(corner))
}

@Composable
private fun Modifier.folderSurface(quiet: Boolean, dim: () -> Float, interactions: InteractionSource): Modifier {
    val colors = LocalLoopColors.current
    val focused by interactions.collectIsFocusedAsState()
    val shape = AppListFolderDefaults.shape
    val edge = when {
        focused -> Modifier.border(2.dp, if (quiet) colors.action else colors.coverInk, shape)
        colors.highContrast -> Modifier.border(1.dp, colors.onBackground, shape)
        else -> Modifier.border(1.dp, if (quiet) Brush.verticalGradient(listOf(colors.hair, colors.hair)) else folderEdge, shape)
    }
    val shadow = if (colors.highContrast) Modifier else Modifier.longCast(
        shape, blur = FolderBlur, insetBy = FolderInset, drop = -FolderInset,
        shadowColor = if (colors == loopColors("paper", MaterialTheme.colorScheme)) PaperCast else FolderCast,
    )
    return then(shadow)
        .clip(shape)
        .drawBehind { drawRect(colors.raised) }
        .then(edge)
        .drawWithContent {
            drawContent()
            val dark = if (colors.highContrast) 0f else dim()
            if (dark > 0f) drawRect(Color.Black.copy(alpha = dark))
        }
}

/** How large a folder is and how much of it shows while others lie on it. */
class AppListFolderSize(val height: Dp, val pitch: Dp, val cover: Dp, internal val nameStyle: TextStyle) {
    /** What the last folder of a pile needs more than the others. */
    val overhang: Dp get() = height - pitch
    internal val fanWidth: Dp get() = FanEnd + cover + FanStep.x * (AppListFolderDefaults.Covers - 1)
}

object AppListFolderDefaults {
    /** How many covers a folder shows. */
    const val Covers: Int = 3

    /** Two edges of covered folders lie this far apart. */
    val edge: Dp = 8.dp
    val shape = RoundedCornerShape(26.dp)

    fun shade(index: Int): Float = index * CoverShade

    /** On a phone the folders slide over each other. */
    @Composable
    fun phone(): AppListFolderSize = folder(height = 196.dp, pitch = 112.dp, cover = 76.dp, nameSize = 22)

    /** On a tablet they lie still, in columns, and show more of themselves. */
    @Composable
    fun tablet(): AppListFolderSize = folder(height = 236.dp, pitch = 132.dp, cover = 80.dp, nameSize = 20)

    /** Larger text gets more room, so the two lines never run under the next folder. */
    @Composable
    private fun folder(height: Dp, pitch: Dp, cover: Dp, nameSize: Int): AppListFolderSize {
        val more = LargeTextRoom * (LocalDensity.current.fontScale - 1f).coerceIn(0f, 1f)
        val name = nameStyle(nameSize)
        return remember(height, pitch, cover, more, name) { AppListFolderSize(height + more, pitch + more, cover, name) }
    }

    /** A list's name, on its folder and on its page: the same letters in every size, because one grows into the other. */
    @Composable
    fun nameStyle(size: Int): TextStyle {
        val font = MaterialTheme.typography.titleLarge.fontFamily
        return remember(font, size) {
            TextStyle(
                fontFamily = font, fontWeight = FontWeight.ExtraBold, fontSize = size.sp, lineHeight = 1.12.em, letterSpacing = (-0.05).em,
                // As wide as the page's name when it is drawn smaller: no rounding to whole pixels.
                textMotion = TextMotion.Animated,
            )
        }
    }
}

private val LargeTextRoom = 64.dp
private const val CoverShade = 0.14f
private const val CoverHeight = 1.5f
private val NameTop = 19.dp
private val LineGap = 6.dp
private val MarkGap = 5.dp
private val MarkSize = 14.dp
private val FanEnd = 18.dp
private val FanTop = 20.dp
private val FanLift = 7.dp
private val FanStep = DpOffset(24.dp, 9.dp)
// Loop's 22 dp CSS blur is an 11 dp sigma. The cast falls up onto the folder behind.
private val FolderBlur = 11.dp
private val FolderInset = 10.dp
private val PaperCast = Color(0x4D483018)
private val FolderCast = Color.Black.copy(alpha = 0.5f)
private val folderEdge = Brush.verticalGradient(
    0f to Color.White.copy(alpha = 0.29f),
    0.12f to Color.White.copy(alpha = 0.11f),
    1f to Color.White.copy(alpha = 0.11f),
)
