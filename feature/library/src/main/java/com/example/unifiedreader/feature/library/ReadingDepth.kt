package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val LocalReadingScroll = staticCompositionLocalOf<LazyGridState?> { null }
internal val LocalJacketPressure = staticCompositionLocalOf<(() -> Float)?> { null }

private const val DriftFraction = 0.075f

internal fun jacketDrift(offset: Int, limit: Float): Float =
    (offset * DriftFraction).coerceIn(0f, limit)

/** Draw-only changes. Pressing anywhere on Continue settles its jacket toward the field.
 * The heading, progress and hit area stay attached to the scroll view. */
@Composable
internal fun ReadingJacket(
    interaction: InteractionSource,
    modifier: Modifier = Modifier,
    content: @Composable (Modifier) -> Unit,
) {
    val motion = !LocalLoopColors.current.highContrast && ValueAnimator.areAnimatorsEnabled()
    val pressed by interaction.collectIsPressedAsState()
    val pressure by animateFloatAsState(
        targetValue = if (motion && pressed) 1f else 0f,
        animationSpec = AppMotion.spatialFast(),
        label = "Jacket pressure",
    )
    val scroll = LocalReadingScroll.current.takeIf { motion }
    CompositionLocalProvider(LocalJacketPressure provides { pressure }) {
        content(
            modifier.graphicsLayer {
                val offset = scroll?.firstVisibleItemScrollOffset ?: 0
                translationY = jacketDrift(offset, 7.dp.toPx()) + pressure * 2.dp.toPx()
                scaleX = 1f - 0.035f * pressure
                scaleY = scaleX
            },
        )
    }
}
