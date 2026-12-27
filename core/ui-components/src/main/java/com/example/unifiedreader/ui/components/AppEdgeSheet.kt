package com.example.unifiedreader.ui.components

import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.calculateEndPadding
import androidx.compose.foundation.layout.calculateStartPadding
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogProperties
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

/** The panel of a wide window: it comes in from its side edge, and a drag towards that edge takes it back. */
@Suppress("ModifierNotUsedAtRoot") // The root is the window with its dimming; the modifier is the panel's, as on a phone.
@Composable
internal fun AppEdgeSheet(
    exit: SheetExit,
    layer: SheetLayer,
    options: AppSheetOptions,
    layout: AppFloatingPanelLayout,
    dismissEnabled: Boolean,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.(dismiss: () -> Unit) -> Unit,
) {
    var closing by remember { mutableStateOf(false) }
    val dismiss = { if (dismissEnabled) closing = true }
    val atStart = layout.alignment == Alignment.CenterStart
    val travel = rememberEdgeTravel(options, atStart, layer.motion)
    val latestDismiss by rememberUpdatedState(exit::complete)
    val cover = LocalSheetCover.current
    LaunchedEffect(closing) {
        if (closing) {
            cover?.setOut()
            travel.leave()
            cover?.land()
            latestDismiss()
        } else {
            travel.arrive()
        }
    }
    AppDialogHost(
        onDismissRequest = dismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        LoopPanelWindow(options.immersive)
        val scope = rememberCoroutineScope()
        BackPullsPanel(enabled = dismissEnabled && !closing, travel, scope, dismiss)
        Box(Modifier.fillMaxSize().graphicsLayer { alpha = exit.opacity }.sheetCoverStage(cover) { travel.progress }) {
            Box(
                Modifier.matchParentSize().testTag("app-sheet-scrim")
                    .graphicsLayer { alpha = travel.progress.coerceIn(0f, 1f) }
                    .background(AppSheetDefaults.scrimFor(layer.nested))
                    .clickable(
                        interactionSource = remember { MutableInteractionSource() },
                        indication = null,
                        onClick = dismiss,
                    ),
            )
            Box(
                Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing).padding(options.wideInsets),
                contentAlignment = edgeAlignment(options, layout),
            ) {
                val drag = Modifier.dragsToEdge(travel, atStart, scope, enabled = dismissEnabled && !closing, onLeave = dismiss)
                EdgeSurface(
                    options, layout, layer, travel,
                    modifier = cover?.panelModifier?.then(modifier) ?: modifier,
                    dragModifier = cover?.insideModifier?.then(drag) ?: drag,
                ) {
                    // A sheet over this one has no cover to carry.
                    CompositionLocalProvider(LocalSheetCover provides null, LocalSheetJacket provides cover?.coverModifier) {
                        content(dismiss)
                    }
                }
            }
        }
    }
}

@Composable
private fun BackPullsPanel(enabled: Boolean, travel: EdgeTravel, scope: CoroutineScope, onBack: () -> Unit) {
    PredictiveBackHandler(enabled) { events ->
        try {
            events.collect { event -> travel.pull(event.progress) }
            onBack()
        } catch (cancelled: CancellationException) {
            scope.launch { travel.letGo() }
            throw cancelled
        }
    }
}

/** The panel's way between its edge and its place, in fractions of the whole distance. */
@Stable
internal class EdgeTravel(val distance: Float, private val backShift: Float, private val still: Boolean) {
    private val shown = Animatable(0f)
    private val back = Animatable(0f)
    private var release = 0f

    /** 0 out of the window, 1 at rest. A pull past its place goes a little over 1. */
    val progress: Float get() = shown.value - back.value * backShift / distance

    /** How far from its place, towards the edge. With animations off the panel stays put and only fades. */
    val offset: Float get() = if (still) 0f else (1f - progress) * distance
    val opacity: Float get() = if (still) progress.coerceIn(0f, 1f) else 1f

    suspend fun arrive() = if (still) fadeWithAnimationsOff { shown.animateTo(1f, it) } else settle()

    suspend fun leave() {
        if (still) fadeWithAnimationsOff { shown.animateTo(0f, it) } else shown.animateTo(0f, AppMotion.sheetOut(SheetGone), release)
    }

    suspend fun pull(gesture: Float) { back.snapTo(gesture) }
    suspend fun letGo() { back.animateTo(0f, AppMotion.spatial()) }

    /** [towardsEdge] in px; the other way it gives only a little. */
    suspend fun drag(towardsEdge: Float) {
        val give = if (towardsEdge < 0f && shown.value >= 1f) PastPlace else 1f
        shown.snapTo((shown.value - towardsEdge * give / distance).coerceAtLeast(0f))
    }

    /** Let go at [velocity] px/s towards the edge: true when the panel leaves. */
    fun leavesAt(velocity: Float, density: Float): Boolean {
        release = -velocity / distance
        val speed = velocity / density
        return speed > LeaveSpeed || (1f - shown.value > LeaveShare && speed > -StaySpeed)
    }

    suspend fun settle() {
        shown.animateTo(1f, AppMotion.sheetIn(), release)
        release = 0f
    }
}

@Composable
private fun rememberEdgeTravel(options: AppSheetOptions, atStart: Boolean, motion: SheetMotion): EdgeTravel {
    val still = remember { animationsOff() }
    val direction = LocalLayoutDirection.current
    val margin = with(options.wideInsets) { if (atStart) calculateStartPadding(direction) else calculateEndPadding(direction) }
    val density = LocalDensity.current
    // Its width, the margin beside it, and the shadow it casts.
    val distance = with(density) { (options.width + margin + EdgeShadow).toPx() }
    return remember {
        EdgeTravel(distance, with(density) { AppMotion.predictiveBackShift.toPx() }, still).also { travel ->
            motion.fromSide = true
            motion.moves = !still
            motion.pushesPage = !options.immersive
            motion.follow { travel.progress }
        }
    }
}

@Composable
private fun Modifier.dragsToEdge(
    travel: EdgeTravel,
    atStart: Boolean,
    scope: CoroutineScope,
    enabled: Boolean,
    onLeave: () -> Unit,
): Modifier {
    val towardsEdge = edgeDirection(atStart)
    val density = LocalDensity.current.density
    return draggable(
        state = rememberDraggableState { delta -> scope.launch { travel.drag(delta * towardsEdge) } },
        orientation = Orientation.Horizontal,
        enabled = enabled,
        onDragStopped = { velocity ->
            if (travel.leavesAt(velocity * towardsEdge, density)) onLeave() else travel.settle()
        },
    )
}

/** 1 when the panel's edge is on the right of the window, -1 on the left. */
@Composable
private fun edgeDirection(atStart: Boolean): Float =
    if (atStart == (LocalLayoutDirection.current == LayoutDirection.Rtl)) 1f else -1f

/** A panel as tall as its content opens under the bar that holds its button, not halfway down the edge. */
@Composable
private fun edgeAlignment(options: AppSheetOptions, layout: AppFloatingPanelLayout): Alignment {
    val edge = when (layout.alignment) {
        Alignment.CenterStart -> Alignment.TopStart
        Alignment.CenterEnd -> Alignment.TopEnd
        else -> null
    }
    if (edge == null || !options.fitContent) return layout.alignment
    val belowBar = (AppTopBarDefaults.contentInset - options.wideInsets.calculateTopPadding()).coerceAtLeast(0.dp)
    return UnderTopBar(with(LocalDensity.current) { belowBar.roundToPx() }, edge)
}

/** At its [edge], [top] px down, or higher when the panel needs the height. */
internal data class UnderTopBar(private val top: Int, private val edge: Alignment = Alignment.TopEnd) : Alignment {
    override fun align(size: IntSize, space: IntSize, layoutDirection: LayoutDirection): IntOffset {
        val corner = edge.align(size, space, layoutDirection)
        return corner.copy(y = top.coerceAtMost(space.height - size.height).coerceAtLeast(0))
    }
}

@Composable
private fun EdgeSurface(
    options: AppSheetOptions,
    layout: AppFloatingPanelLayout,
    layer: SheetLayer,
    travel: EdgeTravel,
    modifier: Modifier = Modifier,
    dragModifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val towardsEdge = edgeDirection(layout.alignment == Alignment.CenterStart)
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(AppSideSheetDefaults.cornerRadius)
    AppPanel(
        modifier = modifier
            .width(options.width)
            .then(if (layout.fillHeight && !options.fitContent) Modifier.fillMaxHeight() else Modifier)
            .graphicsLayer { if (layer.motion.moves) sheetStepBack(layer.push()) }
            .graphicsLayer {
                val shift = towardsEdge * travel.offset
                val opacity = travel.opacity
                translationX = shift
                alpha = opacity
            }
            .then(dragModifier)
            .sheetTag(options)
            .sheetShadow(shape, colors),
        shape = shape,
        color = colors.sheetBase(options.containerColor),
        contentColor = colors.onBackground,
        border = BorderStroke(1.dp, colors.sheetEdge()),
        content = content,
    )
}

private val EdgeShadow = 24.dp
/** So little of the way is left when the panel counts as gone. */
internal const val SheetGone = 0.02f
private const val PastPlace = 0.12f
private const val LeaveShare = 0.33f
private const val LeaveSpeed = 620f
private const val StaySpeed = 200f
