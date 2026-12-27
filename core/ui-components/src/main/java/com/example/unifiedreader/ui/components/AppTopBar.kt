package com.example.unifiedreader.ui.components

import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * The floating glass top bar. It overlays the screen's content, which should keep
 * [AppTopBarDefaults.contentInset] of top padding so nothing starts hidden under it. With
 * [surfaceVisible] false the glass fades away and only the content (icons) stays, for a screen
 * whose own large title sits under the bar until it scrolls away. A [containerColor] replaces
 * the glass with that solid color (the library's selection bar).
 *
 * While the bar is visible the status bar and the gap above the bar fade from the screen's
 * background, so content scrolling up under the bar doesn't show as a strip above it. Its sides
 * sit on the screen's gutter ([appGutter]), so the bar lines up with the content under it.
 */
@Composable
fun AppTopBar(
    modifier: Modifier = Modifier,
    surfaceVisible: Boolean = true,
    showStatusScrim: Boolean = true,
    // The fade behind the status bar; a bar with nothing in it keeps the fade and drops the glass.
    scrimVisible: Boolean = surfaceVisible,
    containerColor: Color? = null,
    content: @Composable BoxWithConstraintsScope.() -> Unit,
) {
    val shape = RoundedCornerShape(UnifiedReaderThemeTokens.presentation.cardCornerRadius)
    val surfaceAlpha by animateFloatAsState(
        targetValue = if (surfaceVisible) 1f else 0f,
        animationSpec = AppMotion.effects(),
        label = "appTopBarSurface",
    )
    val scrimAlpha by animateFloatAsState(
        targetValue = if (scrimVisible) 1f else 0f,
        animationSpec = AppMotion.effects(),
        label = "appTopBarScrim",
    )
    // A solid color fades in over the glass and back out (the library's selection bar), instead of
    // swapping at once; the last color stays drawn while it fades away.
    var solidColor by remember { mutableStateOf(containerColor ?: Color.Transparent) }
    if (containerColor != null) solidColor = containerColor
    val solidAlpha by animateFloatAsState(
        targetValue = if (containerColor != null) 1f else 0f,
        animationSpec = AppMotion.effects(),
        label = "appTopBarSolid",
    )
    val colors = LocalLoopColors.current
    val background = MaterialTheme.colorScheme.background
    val sideMargin = appGutter()
    Box(
        modifier = modifier
            .fillMaxWidth()
            .then(if (showStatusScrim) Modifier.statusScrim(background) { scrimAlpha } else Modifier)
            .padding(
                start = sideMargin,
                end = sideMargin,
                top = AppTopBarDefaults.topMargin,
                bottom = AppTopBarDefaults.bottomMargin,
            ),
    ) {
        if (surfaceAlpha > 0f) {
            Box(
                modifier = Modifier
                    .matchParentSize()
                    .graphicsLayer { alpha = surfaceAlpha }
                    .then(
                        when {
                            colors.highContrast -> Modifier.background(colors.raised, shape).border(1.dp, colors.onBackground, shape)
                            solidAlpha < 1f -> Modifier.barShadow(shape)
                                .appGlass(shape = shape, edgeColor = UnifiedReaderThemeTokens.character.barEdgeColor)
                            else -> Modifier.barShadow(shape)
                        },
                    )
                    .then(if (solidAlpha > 0f) Modifier.background(solidColor.copy(alpha = solidColor.alpha * solidAlpha), shape) else Modifier),
            )
        }
        BoxWithConstraints(
            modifier = Modifier
                .fillMaxWidth()
                .height(AppTopBarDefaults.height)
                .padding(horizontal = AppTopBarDefaults.contentPadding),
            contentAlignment = Alignment.Center,
            content = content,
        )
    }
}

private fun Modifier.barShadow(shape: Shape): Modifier = shadow(
    elevation = AppTopBarDefaults.shadowElevation,
    shape = shape,
    clip = false,
    ambientColor = Color.Black.copy(alpha = 0.35f),
    spotColor = Color.Black.copy(alpha = 0.35f),
)

@Composable
private fun Modifier.statusScrim(background: Color, scrimAlpha: () -> Float): Modifier {
    // On the back layer the clock stands on the colour above the screen's sheet, so the fade ends at the sheet's edge.
    val onSheet = LocalAppBackLayer.current != null
    val statusBarTop = if (onSheet) 0f else WindowInsets.appSystemBars.getTop(LocalDensity.current).toFloat()
    return drawBehind {
        if (scrimAlpha() > 0f) insideSheet(onSheet) {
            val gapBottom = AppTopBarDefaults.topMargin.toPx()
            val top = -statusBarTop
            drawRect(
                brush = Brush.verticalGradient(
                    0f to background,
                    // Solid through the status bar and half the gap, then fading out.
                    ((statusBarTop + gapBottom / 2f) / (statusBarTop + gapBottom)).coerceIn(0f, 1f) to background,
                    1f to background.copy(alpha = 0f),
                    startY = top,
                    endY = gapBottom,
                ),
                topLeft = Offset(0f, top),
                size = Size(size.width, gapBottom - top),
                alpha = scrimAlpha(),
            )
        }
    }
}

object AppTopBarDefaults {
    val height: Dp = 56.dp
    val topMargin: Dp = 12.dp
    val bottomMargin: Dp = 8.dp
    val contentPadding: Dp = 8.dp
    val shadowElevation: Dp = 6.dp

    /** Top padding a screen's scrolling content needs so its first row clears the bar. */
    val contentInset: Dp = topMargin + height + bottomMargin
}
