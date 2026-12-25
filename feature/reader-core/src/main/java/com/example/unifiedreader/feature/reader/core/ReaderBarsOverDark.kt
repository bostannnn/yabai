package com.example.unifiedreader.feature.reader.core

import androidx.compose.material3.ColorScheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors

/**
 * The bars over a page that is near-black in every theme (a comic's): dark glass with light ink in a
 * light theme too, from the theme's own inverse colours. Light glass over black turns a muddy tan.
 * Only the bars: a panel opened from them keeps the app's theme.
 */
@Composable
fun ReaderBarsOverDark(content: @Composable () -> Unit) {
    val colors = LocalLoopColors.current
    val scheme = MaterialTheme.colorScheme
    if (colors.background.luminance() < LightGround) {
        content()
        return
    }
    val dark = remember(scheme) { scheme.inverted() }
    CompositionLocalProvider(LocalLoopColors provides remember(colors, dark) { colors.over(dark) }) {
        MaterialTheme(dark, MaterialTheme.shapes, MaterialTheme.typography, content)
    }
}

/** A light scheme's inverse pair as the whole ground of the bars, the steps between them mixed from the two. */
fun ColorScheme.inverted(): ColorScheme {
    fun mix(ink: Float) = inverseOnSurface.copy(alpha = ink).compositeOver(inverseSurface)
    return copy(
        primary = inversePrimary, onPrimary = inverseSurface,
        primaryContainer = mix(ink = Highest), onPrimaryContainer = inverseOnSurface,
        background = inverseSurface, onBackground = inverseOnSurface,
        surface = inverseSurface, onSurface = inverseOnSurface, onSurfaceVariant = mix(ink = SecondText),
        surfaceContainerLow = inverseSurface, surfaceContainer = mix(ink = Raised), surfaceContainerHigh = mix(ink = Higher),
        surfaceContainerHighest = mix(ink = Highest), outline = mix(ink = ThirdText), outlineVariant = mix(ink = Track),
    )
}

private fun LoopColors.over(dark: ColorScheme) = copy(
    background = dark.background, onBackground = dark.onBackground, raised = dark.surfaceContainerHigh,
    muted = dark.onSurfaceVariant, primary = dark.primary, onPrimary = dark.onPrimary,
    action = dark.primary, onAction = dark.onPrimary,
    surfaceContainerHigh = dark.surfaceContainerHigh, surfaceContainer = dark.surfaceContainer, spot = dark.primary,
)

private const val LightGround = 0.5f

// How much of the light ink is in each step above the dark ground.
private const val Raised = 0.06f
private const val Higher = 0.1f
private const val Highest = 0.14f
private const val Track = 0.24f
private const val ThirdText = 0.6f
private const val SecondText = 0.74f
