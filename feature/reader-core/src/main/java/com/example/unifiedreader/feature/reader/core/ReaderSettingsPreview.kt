package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.graphicsLayer
import com.example.unifiedreader.ui.theme.AppMotion

/**
 * Move only the layer. The reader keeps its viewport, zoom and place while settings change.
 * [pageShare] is how much of the width and height the page fills. A new share glides to its size.
 */
@Composable
fun Modifier.readerSettingsPreview(open: Boolean, pageShare: Size = WholeViewport): Modifier {
    val progress = animateFloatAsState(if (open) 1f else 0f, AppMotion.spatial(), label = "readerSettingsPreview")
    val across = animateFloatAsState(pageShare.width, AppMotion.spatial(), label = "readerPreviewWidth")
    val down = animateFloatAsState(pageShare.height, AppMotion.spatial(), label = "readerPreviewHeight")
    return graphicsLayer {
        val fraction = progress.value.coerceIn(0f, 1f)
        val page = Size(size.width * across.value, size.height * down.value)
        val target = readerPreviewTransform(size.width, size.height, density, page)
        scaleX = 1f + (target.scale - 1f) * fraction
        scaleY = scaleX
        translationX = (target.center.x - size.width / 2f) * fraction
        translationY = (target.center.y - size.height / 2f) * fraction
    }
}

private val WholeViewport = Size(1f, 1f)
