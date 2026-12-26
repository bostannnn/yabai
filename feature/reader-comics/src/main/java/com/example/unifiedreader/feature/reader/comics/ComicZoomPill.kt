package com.example.unifiedreader.feature.reader.comics

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.reader.core.ReaderBarsOverDark
import com.example.unifiedreader.feature.reader.core.ReaderZoomPill
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopReaderDefaults
import com.example.unifiedreader.ui.theme.AppMotion

/** Follow the measured dock, including its strip. Panning only redraws the map. */
@Composable
internal fun BoxScope.ComicZoomPill(
    visible: MutableTransitionState<Boolean>,
    viewport: ComicPageViewportState?,
    position: String,
    dockVisible: Boolean,
    dockHeight: Dp,
) {
    val scope = rememberCoroutineScope()
    val rise = animateDpAsState(
        targetValue = if (dockVisible) dockHeight + AppLayout.gridGap
        else (LoopReaderDefaults.barHeight - LoopReaderDefaults.pillHeight) / 2,
        animationSpec = AppMotion.spatial(),
        label = "comicZoomRise",
    )
    AnimatedVisibility(
        visibleState = visible,
        enter = fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = Modifier.align(Alignment.BottomCenter)
            .windowInsetsPadding(WindowInsets.displayCutout)
            .padding(bottom = LoopReaderDefaults.dockInset)
            .graphicsLayer { translationY = -rise.value.toPx() },
    ) {
        if (viewport != null) {
            ReaderBarsOverDark {
                ReaderZoomPill(
                    positionLabel = position,
                    viewport = viewport::zoomWindow,
                    onWholePage = { viewport.showWholePage(scope) },
                )
            }
        }
    }
}
