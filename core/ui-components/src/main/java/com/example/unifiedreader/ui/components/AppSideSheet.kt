package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.tween
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

interface AppSideSheetScope : ColumnScope {
    /** Leave the sheet before presenting a new route or launching a picker. */
    fun dismiss()
    fun fadeAway() = dismiss()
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
        SheetBody(exit, dismiss, dismissEnabled, layer.motion, content)
    }
    if (layout.mode == AppFloatingPanelMode.BottomSheet) {
        AppBottomSheet(exit, layer, options, dismissEnabled, modifier, body)
    } else {
        AppEdgeSheet(exit, layer, options, layout, dismissEnabled, modifier) { dismiss ->
            Column(Modifier.sheetShade(layer).sheetLight(LocalLoopColors.current, options.containerColor)) {
                body(dismiss)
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
    private val fade = Animatable(1f)
    val opacity get() = fade.value

    suspend fun fadeAway() {
        fade.animateTo(0f, tween(FadeAwayMillis, easing = LinearEasing))
        complete()
    }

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

internal fun Modifier.sheetTag(options: AppSheetOptions): Modifier = options.testTag?.let { testTag(it) } ?: this

object AppSideSheetDefaults {
    val width: Dp = AppLayout.sheetWidth
    val optionsWidth: Dp = 440.dp
    val detailWidth: Dp = 540.dp
    val downloadsWidth: Dp = 474.dp
    val margin: Dp = 16.dp
    val cornerRadius: Dp = 29.dp
}

private const val FadeAwayMillis = 140
