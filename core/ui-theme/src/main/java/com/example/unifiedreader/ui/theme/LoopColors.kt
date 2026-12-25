package com.example.unifiedreader.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.luminance

@Immutable
data class LoopColors(
    val background: Color,
    val onBackground: Color,
    val raised: Color,
    val muted: Color,
    val primary: Color,
    val onPrimary: Color,
    val action: Color,
    val onAction: Color,
    val positive: Color,
    val highlight: Color,
    val alert: Color,
    val danger: Color,
    val surfaceContainerHigh: Color,
    val surfaceContainer: Color,
    val spot: Color,
    val highContrast: Boolean,
) {
    // Loop's soft surface and secondary action ink are mixed in sRGB.
    val soft get() = onBackground.copy(alpha = 0.06f).compositeOver(background)
    val key get() = if (highContrast) onBackground else action.copy(alpha = 0.64f).compositeOver(onBackground)
    // Panel Pop's blue drops below 4.5:1 on the selected wash over a raised surface.
    val onWash get() = if (this == loopPalettes["panel_pop"]) key else action
    // In four themes the muted grey drops below it too; a little ink brings a selected row's small text back.
    val mutedOnWash
        get() = if (mutedFadesOnWash.any { this == loopPalettes[it] }) {
            muted.copy(alpha = 0.8f).compositeOver(onBackground)
        } else {
            muted
        }
    val hair get() = onBackground.copy(alpha = if (highContrast) 0.6f else 0.11f)
    // The empty circle of a check mark: seen before anything is picked, so 3:1 on every ground.
    val emptyRing get() = onBackground.copy(alpha = if (highContrast) 1f else if (background.luminance() < 0.5f) 0.41f else 0.56f)
    val wash get() = action.copy(alpha = 0.13f)
    val edge get() = action.copy(alpha = if (highContrast) 1f else 0.34f)
}

private val mutedFadesOnWash = listOf("panel_pop", "blueprint", "terminal_95", "vhs_night")

val LocalLoopColors = staticCompositionLocalOf { loopPalettes.getValue("graphite") }

fun loopColors(storageKey: String, scheme: ColorScheme): LoopColors {
    val fixed = when (storageKey) {
        "light" -> "paper"
        "dark" -> "graphite"
        else -> storageKey
    }
    return loopPalettes[fixed] ?: with(scheme) {
        LoopColors(
            background, onBackground, surfaceContainer, onSurfaceVariant, primary, onPrimary,
            primary, onPrimary, tertiary, secondary, error, error, surfaceContainerHigh, surfaceContainer, tertiary, highContrast = false,
        )
    }
}
