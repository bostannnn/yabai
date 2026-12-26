package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import com.example.unifiedreader.ui.theme.AppMotion

/** Move only the layer. The reader keeps its viewport, zoom and place while settings change. */
@Composable
fun Modifier.readerSettingsPreview(open: Boolean): Modifier {
    val progress = animateFloatAsState(if (open) 1f else 0f, AppMotion.spatial(), label = "readerSettingsPreview")
    return graphicsLayer {
        val fraction = progress.value.coerceIn(0f, 1f)
        val target = readerPreviewTransform(size.width, size.height, density)
        scaleX = 1f + (target.scale - 1f) * fraction
        scaleY = scaleX
        translationX = (target.center.x - size.width / 2f) * fraction
        translationY = (target.center.y - size.height / 2f) * fraction
    }
}
