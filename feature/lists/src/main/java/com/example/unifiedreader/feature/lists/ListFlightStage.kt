package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBars
import androidx.compose.foundation.layout.width
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.collect

/**
 * The drawer and, over it, the page of the [open] list. The folder you touch comes out and becomes the page: it grows
 * to the whole stage, its covers and its name go to their places on the page, and the books come up under them. Back
 * goes the same way, and a swipe back moves it with the finger. A list whose folder isn't on the screen only fades.
 * With the system's animations off it simply changes.
 *
 * [backEnabled] is false while the page has something of its own to close first.
 */
@Composable
fun ListFlightStage(
    flight: ListFlight,
    open: UserList?,
    itemsById: Map<String, ReadableItem>,
    art: ListFolderArt,
    backEnabled: Boolean,
    onBack: () -> Unit,
    drawer: @Composable () -> Unit,
    page: @Composable (UserList) -> Unit,
    modifier: Modifier = Modifier,
) {
    FlightControl(flight, open, backEnabled, onBack)
    val density = LocalDensity.current
    val status = WindowInsets.statusBars.getTop(density)
    SideEffect {
        flight.clock = status / 2f
        flight.buttons = status + with(density) { BarMiddle.toPx() }
    }
    Box(modifier.onPlaced { flight.stage = it }) {
        // Under a page the drawer isn't there for TalkBack either.
        val quiet = if (flight.shown == null) Modifier else Modifier.clearAndSetSemantics {}
        Box(Modifier.fillMaxSize().placedWhile { flight.shown == null || flight.isFlying }.then(quiet)) { drawer() }
        val shown = flight.shown ?: return@Box
        key(shown.id) {
            Box(Modifier.fillMaxSize().flyingPage(flight)) {
                CompositionLocalProvider(LocalListFlight provides flight) { page(shown) }
            }
            flight.plan?.let { plan -> FlyingParts(flight, plan, shown, itemsById, art) }
        }
    }
}

@Composable
private fun FlightControl(flight: ListFlight, open: UserList?, backEnabled: Boolean, onBack: () -> Unit) {
    val latestOpen by rememberUpdatedState(open)
    val latestOnBack by rememberUpdatedState(onBack)
    // Coming to Lists, or back to it, isn't a flight.
    val arrives = remember { booleanArrayOf(true) }
    var letGo by remember { mutableIntStateOf(0) }
    if (open != null && flight.shown !== open && flight.shown?.id == open.id) SideEffect { flight.shown = open }
    LaunchedEffect(open?.id, letGo) {
        val list = latestOpen
        when {
            arrives[0] -> flight.settle(list)
            list == null -> if (flight.shown != null) flight.flyTo(page = false)
            else -> {
                if (flight.shown?.id != list.id) flight.begin(list)
                if (flight.isFlying || flight.progress < 1f) flight.flyTo(page = true)
            }
        }
        arrives[0] = false
    }
    DisposableEffect(flight) {
        onDispose {
            flight.settle(latestOpen)
            flight.stage = null
        }
    }
    PredictiveBackHandler(enabled = open != null && backEnabled) { events ->
        val moves = ValueAnimator.areAnimatorsEnabled()
        try {
            events.collect { event ->
                if (!moves) return@collect
                flight.takeOff()
                flight.progress = 1f - event.progress * FingerShare
            }
            latestOnBack()
        } catch (cancelled: CancellationException) {
            letGo++
            throw cancelled
        }
    }
}

/** Keeps [content] ready, with its place in the drawer, while the page lies over all of it. */
private fun Modifier.placedWhile(there: () -> Boolean): Modifier = layout { measurable, constraints ->
    val content = measurable.measure(constraints)
    layout(content.width, content.height) { if (there()) content.place(0, 0) }
}

/** The page seen through its folder, which grows to the whole stage. */
private fun Modifier.flyingPage(flight: ListFlight): Modifier = graphicsLayer {
    val plan = flight.plan.takeIf { flight.isFlying }
    val progress = flight.progress
    // Every value each time, as in [ListsPile.lay].
    alpha = when {
        !flight.isFlying -> 1f
        plan == null -> flightRamp(progress, 0f, 1f)
        else -> flightRamp(progress, 0f, FolderHandsOver)
    }
    clip = plan != null
    shape = if (plan == null) RectangleShape else {
        FlightWindow(flightWindow(plan.folder, Rect(Offset.Zero, size), progress), flightCorner(progress).toPx())
    }
}

@Composable
private fun FlyingParts(
    flight: ListFlight,
    plan: ListFlightPlan,
    list: UserList,
    itemsById: Map<String, ReadableItem>,
    art: ListFolderArt,
) {
    // Covers may rise over the folder's upper edge, but never hang out below it.
    Box(
        Modifier.fillMaxSize().clearAndSetSemantics {}.graphicsLayer {
            val window = flightWindow(plan.folder, Rect(Offset.Zero, size), flight.progress)
            clip = true
            alpha = flightRamp(flight.progress, 0f, FolderHandsOver)
            shape = FlightWindow(window.copy(top = window.top - AboveFolder.toPx()), flightCorner(flight.progress).toPx())
        },
    ) {
        val books = remember(list, itemsById) { list.folderBooks(itemsById) }
        plan.covers.asReversed().forEach { cover ->
            (cover.item ?: books.getOrNull(cover.index))?.let { book -> FlyingCover(flight, cover, book, art) }
        }
        plan.name?.let { (from, to) ->
            Text(
                list.name,
                Modifier.width(with(LocalDensity.current) { to.width.toDp() }).graphicsLayer {
                    val share = flightName(flight.progress)
                    // The folder's name is the page's, only smaller.
                    val size = lerp(FolderNameShare, 1f, share)
                    translationX = lerp(from.left, to.left, share)
                    translationY = lerp(from.top, to.top, share)
                    scaleX = size
                    scaleY = size
                    transformOrigin = TransformOrigin(0f, 0f)
                },
                color = LocalLoopColors.current.coverInk,
                style = AppListFolderDefaults.nameStyle(ListPageNameSize),
                maxLines = ListPageNameLines, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

@Composable
private fun FlyingCover(flight: ListFlight, cover: ListFlightCover, book: ReadableItem, art: ListFolderArt) {
    val size = with(LocalDensity.current) { cover.to.size.toDpSize() }
    val shade = AppListFolderDefaults.shade(cover.index)
    art.cover(
        book,
        Modifier.size(size).graphicsLayer {
            val at = flightCover(cover, flight.progress, Arc.toPx())
            val scale = at.width / cover.to.width
            translationX = at.left
            translationY = at.top
            scaleX = scale
            scaleY = scale
            transformOrigin = TransformOrigin(0f, 0f)
        }.drawWithContent {
            drawContent()
            val dark = flightShade(cover, flight.progress, shade)
            if (dark > 0f) drawRoundRect(Color.Black.copy(alpha = dark), cornerRadius = CornerRadius(CoverCorner.toPx()))
        },
    )
}

private class FlightWindow(private val window: Rect, private val corner: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline =
        Outline.Rounded(RoundRect(window, CornerRadius(corner)))
}

/** Round as the folder until it nears the edges of the screen. */
private fun flightCorner(progress: Float) = FolderCorner * (1f - flightRamp(progress, CornerOpens, 1f))

/** A whole swipe back brings the page this far; the rest follows when the finger lets go. */
private const val FingerShare = 0.6f

/** Until here the folder is still there under the page, so its line fades instead of blinking. */
internal const val FolderHandsOver = 0.12f
private const val CornerOpens = 0.55f
private val BarMiddle = 28.dp
private const val FolderNameShare = 22f / ListPageNameSize
private val FolderCorner = 26.dp
private val CoverCorner = 5.dp
private val AboveFolder = 60.dp
private val Arc = 30.dp
