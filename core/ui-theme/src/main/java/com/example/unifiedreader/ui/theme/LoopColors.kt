package com.example.unifiedreader.ui.theme

import androidx.compose.material3.ColorScheme
import androidx.compose.runtime.Immutable
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color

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
    val highContrast: Boolean,
) {
    // Graphite's reading-time panel has its own violet light in Loop.
    val journalGlow get() = if (this == loopPalettes["graphite"]) Color(0xFF9748FF) else action
    val journalHourTop get() = if (this == loopPalettes["graphite"]) Color(0xFF49F9FF) else positive
    val journalHourBase get() = if (this == loopPalettes["graphite"]) Color(0xFF008DFF) else positive
    val journalPeak get() = if (this == loopPalettes["graphite"]) Color(0xFFFFCC19) else highlight
    val hair get() = onBackground.copy(alpha = if (highContrast) 0.6f else 0.11f)
    val wash get() = action.copy(alpha = 0.13f)
    val edge get() = action.copy(alpha = if (highContrast) 1f else 0.34f)
}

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
            primary, onPrimary, tertiary, secondary, error, error, highContrast = false,
        )
    }
}
