package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.interaction.InteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val LocalJacketPressure = staticCompositionLocalOf<(() -> Float)?> { null }

/** Draw-only. Pressing anywhere on Continue settles its jacket toward the field. */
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
    CompositionLocalProvider(LocalJacketPressure provides { pressure }) {
        content(
            modifier.graphicsLayer {
                translationY = pressure * 2.dp.toPx()
                scaleX = 1f - 0.035f * pressure
                scaleY = scaleX
            },
        )
    }
}
