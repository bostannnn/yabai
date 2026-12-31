package com.example.unifiedreader.feature.reader.comics

import androidx.compose.animation.core.MutableTransitionState
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.runtime.Composable
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.feature.reader.core.ReaderBarsOverDark
import com.example.unifiedreader.feature.reader.core.ReaderZoomOverlay
import com.example.unifiedreader.feature.reader.core.ReaderZoomPill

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
    ReaderZoomOverlay(
        visibleState = visible,
        dockHeight = if (dockVisible) dockHeight else null,
        roundRiseToPixels = false,
        riseLabel = "comicZoomRise",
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
