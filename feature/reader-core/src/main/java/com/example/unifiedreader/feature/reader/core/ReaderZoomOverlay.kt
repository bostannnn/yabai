package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.theme.AppMotion

/** Pass the measured dock height including the strip, or null when the dock is hidden. */
@Composable
fun BoxScope.ReaderZoomOverlay(
    visibleState: MutableTransitionState<Boolean>,
    dockHeight: Dp?,
    roundRiseToPixels: Boolean,
    riseLabel: String,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    val rise = animateDpAsState(
        targetValue = if (dockHeight != null) dockHeight + AppLayout.gridGap else (Reader.barHeight - Reader.pillHeight) / 2,
        animationSpec = AppMotion.spatial(),
        label = riseLabel,
    )
    // PDF moves in whole pixels. Comics keep the fractional translation throughout the spring.
    val placement = if (roundRiseToPixels) {
        Modifier.offset { IntOffset(0, -rise.value.roundToPx()) }
    } else {
        Modifier.graphicsLayer { translationY = -rise.value.toPx() }
    }
    AnimatedVisibility(
        visibleState = visibleState,
        enter = fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = modifier.align(Alignment.BottomCenter)
            .windowInsetsPadding(WindowInsets.displayCutout)
            .padding(bottom = Reader.dockInset)
            .then(placement),
    ) {
        content()
    }
}
