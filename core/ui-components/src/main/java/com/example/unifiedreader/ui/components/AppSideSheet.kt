package com.example.unifiedreader.ui.components

import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.IntSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.window.DialogProperties
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.launch

interface AppSideSheetScope : ColumnScope {
    /** Leave the sheet before presenting a new route or launching a picker. */
    fun dismiss()
    fun dismissThen(action: () -> Unit)
}

/** The same panel, typography and dismissal contract on both sides of the width breakpoint. */
@Composable
fun AppAdaptiveSheet(
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    options: AppSheetOptions = AppSheetOptions(),
    dismissEnabled: Boolean = true,
    onDismissCancelled: () -> Unit = {},
    content: @Composable AppSideSheetScope.() -> Unit,
) {
    val layout = resolveAppFloatingPanelLayout(options.placement, currentAppWindowWidth(), options.width)
    val latestDismiss by rememberUpdatedState(onDismissRequest)
    val latestCancel by rememberUpdatedState(onDismissCancelled)
    val layer = rememberSheetLayer()
    val exit = remember(layout.mode) { SheetExit({ latestCancel() }) { latestDismiss() } }
    DisposableEffect(exit) { onDispose { exit.cancel() } }
    val body: @Composable ColumnScope.(dismiss: () -> Unit) -> Unit = { dismiss ->
        SheetBody(exit, dismiss, dismissEnabled, content)
    }
    if (layout.mode == AppFloatingPanelMode.BottomSheet) {
        AppBottomSheet(exit, layer, options, dismissEnabled, modifier, body)
    } else {
        AppEdgeSheet(exit::complete, layer, options, layout, dismissEnabled) { visible, back, dismiss ->
            EdgeSurface(options, layout, visible, back, modifier) {
                Column(Modifier.sheetShade(layer.covered).sheetLight(LocalLoopColors.current, options.containerColor)) {
                    body(dismiss)
                }
            }
        }
    }
}

data class AppSheetOptions(
    val placement: AppFloatingPanelPlacement = AppFloatingPanelPlacement.End,
    val width: Dp = AppSideSheetDefaults.optionsWidth,
    val fitContent: Boolean = true,
    val wideInsets: PaddingValues = PaddingValues(AppSideSheetDefaults.margin),
    val maxBottomHeight: Dp = Dp.Unspecified,
    val immersive: Boolean = false,
    val expandable: Boolean = false,
    val testTag: String? = null,
    val containerColor: Color? = null,
)

/** Only the first command wins while the surface is exiting. */
internal class SheetExit(private val cancelled: () -> Unit = {}, private val close: () -> Unit) {
    private var closing = false
    private var after: (() -> Unit)? = null
    private var closed = false

    fun schedule(action: (() -> Unit)? = null): Boolean {
        if (closing || closed) return false
        closing = true
        after = action
        return true
    }

    fun cancel() {
        if (!closing || closed) return
        after = null
        closing = false
        cancelled()
    }

    fun complete() {
        if (closed) return
        closed = true
        close()
        after?.invoke()
        after = null
    }
}

@Composable
private fun AppEdgeSheet(
    onDismissRequest: () -> Unit,
    layer: SheetLayer,
    options: AppSheetOptions,
    layout: AppFloatingPanelLayout,
    dismissEnabled: Boolean,
    content: @Composable (visibility: () -> Float, back: () -> Float, dismiss: () -> Unit) -> Unit,
) {
    var closing by remember { mutableStateOf(false) }
    val dismiss = { if (dismissEnabled) closing = true }
    val visibility = remember { Animatable(0f) }
    val latestDismiss by rememberUpdatedState(onDismissRequest)
    LaunchedEffect(closing) {
        visibility.animateTo(if (closing) 0f else 1f, sheetMotion())
        if (closing) latestDismiss()
    }
    AppDialogHost(
        onDismissRequest = dismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        LoopPanelWindow(options.immersive)
        val back = remember { Animatable(0f) }
        val scope = rememberCoroutineScope()
        PredictiveBackHandler(enabled = dismissEnabled && !closing) { events ->
            try {
                events.collect { event -> back.snapTo(event.progress) }
                dismiss()
            } catch (cancelled: CancellationException) {
                scope.launch { back.animateTo(0f, AppMotion.spatial()) }
                throw cancelled
            }
        }
        Box(Modifier.fillMaxSize()) {
            Box(
                Modifier.matchParentSize().testTag("app-sheet-scrim")
                    .graphicsLayer { alpha = visibility.value * (1f - back.value) }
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
                content({ visibility.value }, { back.value }, dismiss)
            }
        }
    }
}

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
    visibility: () -> Float,
    back: () -> Float,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val rtl = LocalLayoutDirection.current == LayoutDirection.Rtl
    val atStart = layout.alignment == Alignment.CenterStart
    val direction = if (atStart == rtl) 1f else -1f
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(AppSideSheetDefaults.cornerRadius)
    AppPanel(
        modifier = modifier
            .width(options.width)
            .then(if (layout.fillHeight && !options.fitContent) Modifier.fillMaxHeight() else Modifier)
            .sheetTag(options)
            .graphicsLayer {
                translationX = direction * (12.dp.toPx() * (1f - visibility()) + AppMotion.predictiveBackShift.toPx() * back())
            }
            .sheetShadow(shape, colors, visibility)
            .graphicsLayer { alpha = visibility() },
        shape = shape,
        color = colors.sheetBase(options.containerColor),
        contentColor = colors.onBackground,
        border = BorderStroke(1.dp, colors.sheetEdge()),
        content = content,
    )
}

private const val PanelDuration = 190
private const val PanelEaseOutX = 0.18f
private const val PanelEaseOutY = 0.8f
private fun sheetMotion() = tween<Float>(PanelDuration, easing = CubicBezierEasing(PanelEaseOutX, PanelEaseOutY, PanelEaseOutX, 1f))

internal fun Modifier.sheetTag(options: AppSheetOptions): Modifier = options.testTag?.let { testTag(it) } ?: this

object AppSideSheetDefaults {
    val width: Dp = AppLayout.sheetWidth
    val optionsWidth: Dp = 440.dp
    val detailWidth: Dp = 540.dp
    val downloadsWidth: Dp = 474.dp
    val margin: Dp = 16.dp
    val cornerRadius: Dp = 29.dp
}
