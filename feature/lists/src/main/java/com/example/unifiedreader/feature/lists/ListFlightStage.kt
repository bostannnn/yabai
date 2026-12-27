package com.example.unifiedreader.feature.lists

import android.animation.ValueAnimator
import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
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
import androidx.compose.ui.AbsoluteAlignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.TransformOrigin
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.util.lerp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppCoverFlight
import com.example.unifiedreader.ui.components.AppCoverPace
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.FlyingCover
import com.example.unifiedreader.ui.components.flightPileShade
import com.example.unifiedreader.ui.components.flightRamp
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.LocalAppSheetPlace
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors
import kotlin.coroutines.cancellation.CancellationException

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
        flight.page.catalog = itemsById
        flight.clock = status / 2f
        flight.buttons = status + with(density) { BarMiddle.toPx() }
    }
    Box(modifier.onPlaced { flight.stage = it }) {
        // Under a page the drawer isn't there for TalkBack either.
        val quiet = if (flight.shown == null) Modifier else Modifier.clearAndSetSemantics {}
        Box(Modifier.fillMaxSize().placedWhile { flight.shown == null || flight.isFlying }.then(quiet)) { drawer() }
        val shown = flight.shown ?: return@Box
        key(shown.id) {
            // The flight outlives the screen, its page doesn't.
            DisposableEffect(flight) { onDispose(flight.page::clear) }
            Box(Modifier.fillMaxSize().flyingPage(flight)) {
                // While the drawer is still visible it needs its paper, even if the page already has a pane.
                val sheet = if (flight.isFlying) null else LocalAppSheetPlace.current
                CompositionLocalProvider(LocalListFlight provides flight, LocalAppSheetPlace provides sheet) { page(shown) }
            }
            flight.plan?.let { plan -> FlyingParts(flight, plan, shown, art) }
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
            else -> flight.open(list)
        }
        arrives[0] = false
    }
    DisposableEffect(flight) {
        onDispose {
            flight.settle(latestOpen)
            flight.page.catalog = emptyMap()
            flight.stage = null
        }
    }
    val leaving by rememberUpdatedState(LocalAppScreenLeaving.current)
    PredictiveBackHandler(enabled = open != null && backEnabled && !leaving) { events ->
        val moves = ValueAnimator.areAnimatorsEnabled()
        try {
            flight.follow { moved -> events.collect { if (moves) moved(it.progress) } }
            if (leaving) letGo++ else latestOnBack()
        } catch (cancelled: CancellationException) {
            letGo++
            throw cancelled
        }
    }
}

private suspend fun ListFlight.open(list: UserList) {
    if (shown?.id != list.id) begin(list)
    if (isFlying || progress < 1f) flyTo(page = true)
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
    art: ListFolderArt,
) {
    val ltr = LocalLayoutDirection.current == LayoutDirection.Ltr
    // Covers may rise over the folder's upper edge, but never hang out below it, nor lie on the list's own books.
    Box(
        Modifier.fillMaxSize().clearAndSetSemantics {}.graphicsLayer {
            val progress = flight.progress
            val window = flightWindow(plan.folder, Rect(Offset.Zero, size), progress)
            val corner = flightCorner(progress).toPx()
            clip = true
            alpha = flightRamp(progress, 0f, FolderHandsOver)
            val seen = besideSheet(window, plan.sheet, size.width, progress, ltr)
            shape = FlightWindow(seen.copy(top = seen.top - AboveFolder.toPx()), corner)
        },
        contentAlignment = FlightOrigin,
    ) {
        plan.covers.asReversed().forEach { cover ->
            val path = AppCoverFlight(
                cover.index, cover.from, cover.to, AppListFolderDefaults.shade(cover.index), flightPileShade(cover.rank),
            )
            FlyingCover(path, AppCoverPace.Folder, { flight.progress }) { art.cover(cover.item, it) }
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
                color = list.flightNameInk(LocalLoopColors.current),
                style = AppListFolderDefaults.nameStyle(ListPageNameSize),
                maxLines = ListPageNameLines, overflow = TextOverflow.Ellipsis,
            )
        }
    }
}

// The measured rectangles use physical left coordinates in either writing direction.
internal val FlightOrigin = AbsoluteAlignment.TopLeft

internal fun UserList.flightNameInk(colors: LoopColors) = listPageInk(entries.isEmpty(), colors).first

private class FlightWindow(private val window: Rect, private val corner: Float) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline =
        Outline.Rounded(RoundRect(window, CornerRadius(corner)))
}

/** Round as the folder until it nears the edges of the screen. */
private fun flightCorner(progress: Float) = FolderCorner * (1f - flightRamp(progress, CornerOpens, 1f))

/** Until here the folder is still there under the page, so its line fades instead of blinking. */
internal const val FolderHandsOver = 0.12f
private const val CornerOpens = 0.55f
private val BarMiddle = 28.dp
private const val FolderNameShare = 22f / ListPageNameSize
private val FolderCorner = 26.dp
private val AboveFolder = 60.dp
