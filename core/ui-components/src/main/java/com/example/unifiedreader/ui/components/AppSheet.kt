package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.WindowInsetsSides
import androidx.compose.foundation.layout.asPaddingValues
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.only
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.SheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.layout
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.dismiss
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.ui.components.R
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.roundToInt
import kotlinx.coroutines.launch

/** Material owns drag, nested scrolling, keyboard animation, focus and Back on compact windows.
 * Constrain the body only. The surface extends behind navigation, with safe padding inside it.
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun AppBottomSheet(
    exit: SheetExit,
    layer: SheetLayer,
    options: AppSheetOptions,
    dismissEnabled: Boolean,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.(dismiss: () -> Unit) -> Unit,
) {
    val expandable = options.expandable && currentAppWindowHeight() != AppWindowHeight.Compact
    val zoom = LocalSheetZoom.current
    val ride = rememberBottomSheetRide(exit, expandable, dismissEnabled)
    val hide: () -> Unit = { if (dismissEnabled) ride.leave(exit) }
    val colors = LocalLoopColors.current
    SideEffect {
        layer.motion.fromSide = false
        layer.motion.moves = ride.ownPace
        layer.motion.pushesPage = !options.immersive
        layer.motion.follow { ride.progress }
    }
    ModalBottomSheet(
        modifier = Modifier.graphicsLayer { if (layer.motion.moves) sheetStepBack(layer.push(), ride.rise.middle(size.height)) }
            .graphicsLayer { alpha = exit.opacity }
            .fadesWith(ride.fade)
            .then(zoom?.motion(ride.state) ?: Modifier)
            .sheetShadow(AppSheetDefaults.shape, colors, readerBottom = options.immersive, slide = ride.rise::offset),
        onDismissRequest = { if (dismissEnabled) exit.complete() },
        sheetState = ride.state,
        containerColor = colors.sheetBase(options.containerColor),
        contentColor = colors.onBackground,
        shape = AppSheetDefaults.shape,
        // Material animates this layer. Multiplying it by offset adds a second fade.
        scrimColor = AppSheetDefaults.scrimFor(layer.nested).let { it.copy(alpha = it.alpha * ride.opacity * exit.opacity) },
        dragHandle = null,
        contentWindowInsets = { WindowInsets(0, 0, 0, 0) },
    ) {
        LoopPanelWindow(options.immersive)
        ride.rise.window = LocalWindowInfo.current.containerSize.height
        val keyboard = WindowInsets.ime
        val density = LocalDensity.current
        ride.rise.keyboard = { keyboard.getBottom(density) }
        Column(modifier.fillMaxWidth().bottomSheetBody(ride, layer, options, zoom, expandable)) {
            AppSheetHandle(dismissEnabled) { if (exit.schedule()) hide() }
            content(hide)
        }
    }
}

/** From the outside in: how tall it may be, its shade while covered, its edge and light, and the room it keeps clear. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Modifier.bottomSheetBody(
    ride: BottomSheetRide,
    layer: SheetLayer,
    options: AppSheetOptions,
    zoom: SheetZoom?,
    expandable: Boolean,
): Modifier {
    val colors = LocalLoopColors.current
    val bounded = options.maxBottomHeight != Dp.Unspecified
    return onSizeChanged { ride.rise.height = it.height }
        .then(zoom?.body ?: Modifier)
        .then(if (bounded) Modifier.heightIn(max = options.maxBottomHeight) else Modifier)
        .sheetTag(options)
        .sheetShade(layer)
        .border(1.dp, colors.sheetEdge(), AppSheetDefaults.shape)
        .sheetLight(colors, options.containerColor, readerBottom = options.immersive)
        .then(if (expandable && bounded) Modifier.visibleSheetBody(ride.state) else Modifier)
        .sheetInsets(zoom != null)
}

/** Material moves a full-size sheet below the window at its half-height stop. Keep the
 * outer height (and therefore the anchors) fixed, but let a bounded list measure just
 * its visible area so reveal/scroll-to-item can reach the selected row on opening.
 */
@Composable
@OptIn(ExperimentalMaterial3Api::class)
private fun Modifier.visibleSheetBody(state: SheetState): Modifier {
    val windowHeight = LocalWindowInfo.current.containerSize.height
    return layout { measurable, constraints ->
        val offset = if (state.hasExpandedState) state.requireOffset().roundToInt() else windowHeight
        val visible = sheetViewportHeight(windowHeight, constraints.maxHeight, offset)
        val child = measurable.measure(constraints.copy(minHeight = 0, maxHeight = visible))
        layout(child.width, constraints.maxHeight) { child.place(0, 0) }
    }
}

internal fun sheetViewportHeight(window: Int, maximum: Int, offset: Int): Int =
    if (window <= 0) maximum else (window - offset).coerceAtLeast(window / 2).coerceAtMost(maximum)

internal val LocalSheetPresented = staticCompositionLocalOf { false }

@Composable
internal fun SheetBody(
    exit: SheetExit,
    hide: () -> Unit,
    dismissEnabled: Boolean,
    motion: SheetMotion,
    content: @Composable AppSideSheetScope.() -> Unit,
) {
    CompositionLocalProvider(
        LocalSheetPresented provides true,
        LocalSheetMotion provides motion,
        LocalRowsOnGround provides false,
        LocalAppScreenBackGesture provides null,
    ) {
        Box(Modifier.fillMaxWidth()) {
            Column(Modifier.fillMaxWidth().blockFollowsSheet(motion)) {
                val scope = rememberCoroutineScope()
                val body = object : AppSideSheetScope, ColumnScope by this {
                    override fun dismiss() {
                        if (dismissEnabled && exit.schedule()) hide()
                    }
                    override fun fadeAway() {
                        if (dismissEnabled && exit.schedule()) scope.launch { exit.fadeAway() }
                    }
                    override fun dismissThen(action: () -> Unit) {
                        if (dismissEnabled && exit.schedule(action)) hide()
                    }
                }
                body.content()
            }
            AppToastHost(modifier = Modifier.matchParentSize(), aboveNavigationBar = false)
        }
    }
}

@Composable
private fun Modifier.sheetInsets(zoom: Boolean): Modifier {
    val safe = WindowInsets.safeDrawing
    if (!zoom) return windowInsetsPadding(safe)
    val top = safe.only(WindowInsetsSides.Top)
    return padding(top.asPaddingValues()).consumeWindowInsets(top).windowInsetsPadding(safe)
}

@Composable
private fun ColumnScope.AppSheetHandle(enabled: Boolean, hide: () -> Unit) {
    val dismissLabel = stringResource(R.string.app_sheet_dismiss)
    Box(
        Modifier.align(Alignment.CenterHorizontally)
            .testTag("app-sheet-grabber")
            .semantics {
                if (enabled) dismiss(dismissLabel) {
                    hide()
                    true
                }
            }
            .padding(vertical = AppSheetDefaults.handleVerticalPadding)
            .size(width = AppSheetDefaults.handleWidth, height = AppSheetDefaults.handleHeight)
            .background(
                LocalLoopColors.current.onBackground.copy(alpha = 0.28f),
                RoundedCornerShape(AppSheetDefaults.handleCornerRadius),
            ),
    )
}

object AppSheetDefaults {
    const val dim = 0.22f
    val scrim = Color.Black.copy(alpha = dim)
    // Keep a specified color on child sheets so Material still intercepts outside taps.
    internal fun scrimFor(nested: Boolean): Color = if (nested) Color.Transparent else scrim

    val cornerRadius: Dp = 34.dp
    val shape = RoundedCornerShape(topStart = cornerRadius, topEnd = cornerRadius)
    val handleWidth: Dp = 38.dp
    val handleHeight: Dp = 4.dp
    val handleCornerRadius: Dp = 2.dp
    val handleVerticalPadding: Dp = 7.dp
}
