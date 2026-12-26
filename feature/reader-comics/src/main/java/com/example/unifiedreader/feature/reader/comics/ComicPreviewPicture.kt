package com.example.unifiedreader.feature.reader.comics

import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

// A page's width against the strip's height: 2:3 until its size is known, then its own shape
// within these bounds (a double-page scan stays visibly landscape).
private const val FallbackPageWidthRatio = 2f / 3f
private const val MinPageWidthRatio = 0.4f
private const val MaxPageWidthRatio = 1.4f
private const val MaxWidePageWidthRatio = 2.4f

/** Keep the plate in place as the first picture arrives. New versions replace it at full opacity. */
@Composable
internal fun ComicPreviewPicture(
    page: ComicPageSpec,
    result: ComicPagePreviewResult?,
    modifier: Modifier = Modifier,
) {
    val opacity = remember(page.id) { Animatable(0f) }
    Box(modifier.background(LocalLoopColors.current.wash)) {
        if (result is ComicPagePreviewResult.Success) {
            LaunchedEffect(opacity) {
                if (opacity.value < 1f) opacity.animateTo(1f, AppMotion.effects())
            }
            Image(
                bitmap = result.image,
                contentDescription = page.contentDescription,
                modifier = Modifier.fillMaxSize().graphicsLayer { alpha = opacity.value },
                contentScale = ContentScale.Fit,
            )
        }
    }
}

internal fun previewPageWidth(
    spreadPage: ComicSpreadPage,
    result: ComicPagePreviewResult?,
    previewHeight: Dp,
): Dp {
    val metadata = spreadPage.metadata
    val aspectRatio: Float? = when {
        metadata != null && metadata.height > 0 -> metadata.width / metadata.height.toFloat()
        result is ComicPagePreviewResult.Success && result.image.height > 0 -> result.image.width / result.image.height.toFloat()
        else -> null
    }
    val width = previewHeight * (aspectRatio ?: FallbackPageWidthRatio)
    val maxRatio = if (aspectRatio != null && aspectRatio >= ComicPageMetadata.DefaultWidePageAspectRatioThreshold) {
        MaxWidePageWidthRatio
    } else {
        MaxPageWidthRatio
    }
    return width
        .coerceAtLeast(previewHeight * MinPageWidthRatio)
        .coerceAtMost(previewHeight * maxRatio)
}
