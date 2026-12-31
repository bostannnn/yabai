package com.example.unifiedreader.feature.library

import androidx.compose.animation.animateColorAsState
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.theme.AppCoverColors
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.appCoverColors
import com.example.unifiedreader.ui.theme.isAppThemeDark
import kotlin.math.max

/**
 * The colours of [item]'s cover for this theme (see [appCoverColors]), or null while they load,
 * when the book has no cover image, or when the cover cannot be read. The grid and lists stay
 * neutral; this is for the reading card, the book page and the reader.
 */
@Composable
fun rememberLibraryCoverColors(
    item: ReadableItem?,
): AppCoverColors? {
    val swatches = rememberLibraryCoverSwatches(item).swatches
    val dark = isAppThemeDark
    val primary = MaterialTheme.colorScheme.primary
    val onPrimary = MaterialTheme.colorScheme.onPrimary
    return remember(swatches, dark, primary, onPrimary) {
        swatches?.let { appCoverColors(it, dark = dark, fallbackAccent = primary, fallbackOnAccent = onPrimary) }
    }
}

@Composable
internal fun rememberLibraryCoverSwatches(item: ReadableItem?): LibraryCoverSwatches =
    rememberCoverPalette(item) { pixelCount, start ->
        LibraryPerfLog.logSince("cover.palette extract [$pixelCount px]", start)
    }

/**
 * [target], with every colour easing to its new value (the effects spring), so a palette that
 * arrives after the first frame fades in instead of switching.
 */
@Composable
fun animateCoverColors(target: AppCoverColors): AppCoverColors {
    @Composable
    fun animate(color: Color, label: String): Color =
        animateColorAsState(targetValue = color, animationSpec = AppMotion.effects(), label = label).value
    return AppCoverColors(
        tintStart = animate(target.tintStart, "coverTintStart"),
        tintEnd = animate(target.tintEnd, "coverTintEnd"),
        content = animate(target.content, "coverContent"),
        track = animate(target.track, "coverTrack"),
        accent = animate(target.accent, "coverAccent"),
        onAccent = animate(target.onAccent, "coverOnAccent"),
        accentContainer = animate(target.accentContainer, "coverAccentContainer"),
        onAccentContainer = animate(target.onAccentContainer, "coverOnAccentContainer"),
    )
}

/**
 * The cover tint behind a card or a page: the first ambient colour, with the second glowing in
 * from the far corner. Gradients only; no live blur.
 */
fun Modifier.coverTint(colors: AppCoverColors): Modifier = drawBehind {
    drawRect(colors.tintStart)
    drawRect(
        Brush.radialGradient(
            colors = listOf(colors.tintEnd, colors.tintEnd.copy(alpha = 0f)),
            center = Offset(size.width, size.height),
            radius = max(size.width, size.height) * CoverTintReach,
        ),
    )
}

private const val CoverTintReach = 0.95f
