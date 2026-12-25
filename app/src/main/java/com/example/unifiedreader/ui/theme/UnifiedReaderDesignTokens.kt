package com.example.unifiedreader.ui.theme

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Shapes
import androidx.compose.material3.Typography
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.ExperimentalTextApi
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.Font
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontVariation
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.R

/** Three radii for the whole app: cover (6), control (12), container (20). */
internal val UnifiedReaderShapes = Shapes(
    extraSmall = RoundedCornerShape(6.dp),
    small = RoundedCornerShape(12.dp),
    medium = RoundedCornerShape(12.dp),
    large = RoundedCornerShape(20.dp),
    extraLarge = RoundedCornerShape(20.dp),
)

/**
 * The one UI typeface: Manrope, bundled as a variable font (full Cyrillic, weights 200-800).
 * Book text in the EPUB reader has its own fonts; this family is for the app's chrome only.
 *
 * Loop sets text at weights between the named ones, so the named weights draw at Loop's:
 * supporting text at 510, captions at 560, row titles and actions at 690, headings at 780. A style
 * that needs an exact Loop weight asks for it by number; a number missing from [LoopWeights] would
 * silently draw the nearest one, which `UnifiedReaderTypographyTest` catches.
 */
internal val UnifiedReaderFontFamily = FontFamily(
    LoopNamedWeights.map { (weight, axis) -> manropeFont(weight, axis) } +
        LoopWeights.map { weight -> manropeFont(FontWeight(weight), weight) },
)

private val LoopNamedWeights
    get() = listOf(
        FontWeight.Normal to 510,
        FontWeight.Medium to 560,
        FontWeight.SemiBold to 690,
        FontWeight.Bold to 780,
        FontWeight.ExtraBold to 800,
    )

private val LoopWeights
    get() = listOf(450, 510, 520, 550, 560, 570, 620, 640, 650, 660, 670, 680, 690, 740, 780, 790)

@OptIn(ExperimentalTextApi::class)
private fun manropeFont(weight: FontWeight, axis: Int): Font = Font(
    resId = R.font.manrope,
    weight = weight,
    variationSettings = FontVariation.Settings(FontVariation.weight(axis)),
)

/** Material's roles at Loop's weights and spacing (`docs/design/system/project/tokens.json`, "type"). */
internal val UnifiedReaderTypography = Typography(
    displayLarge = manrope(size = 57, lineHeight = 60, weight = 800, spacing = -0.06),
    displayMedium = manrope(size = 48, lineHeight = 52, weight = 800, spacing = -0.06),
    displaySmall = manrope(size = 36, lineHeight = 40, weight = 800, spacing = -0.055),
    headlineLarge = manrope(size = 32, lineHeight = 37, weight = 800, spacing = -0.045),
    headlineMedium = manrope(size = 28, lineHeight = 33, weight = 790, spacing = -0.045),
    headlineSmall = manrope(size = 24, lineHeight = 29, weight = 790, spacing = -0.04),
    titleLarge = manrope(size = 22, lineHeight = 27, weight = 790, spacing = -0.038),
    titleMedium = manrope(size = 16, lineHeight = 22, weight = 690, spacing = -0.0225),
    titleSmall = manrope(size = 14, lineHeight = 20, weight = 690, spacing = -0.02),
    bodyLarge = manrope(size = 16, lineHeight = 22, weight = 520, spacing = -0.018),
    bodyMedium = manrope(size = 14, lineHeight = 20, weight = 510, spacing = -0.012),
    bodySmall = manrope(size = 12, lineHeight = 16, weight = 510, spacing = -0.015),
    labelLarge = manrope(size = 14, lineHeight = 20, weight = 690, spacing = -0.02),
    labelMedium = manrope(size = 12, lineHeight = 16, weight = 650, spacing = -0.015),
    labelSmall = manrope(size = 11, lineHeight = 16, weight = 650, spacing = -0.015),
)

private fun manrope(size: Int, lineHeight: Int, weight: Int, spacing: Double) = TextStyle(
    fontFamily = UnifiedReaderFontFamily,
    fontWeight = FontWeight(weight),
    fontSize = size.sp,
    lineHeight = lineHeight.sp,
    letterSpacing = spacing.em,
)

internal object UnifiedReaderPalette {
    val Ink = Color(0xFF1B1C1F)
    val Paper = Color(0xFFFFF8F0)
    val WarmSurface = Color(0xFFFFFBF7)
    val SoftOutline = Color(0xFFD2C8BC)
    val CoverBlue = Color(0xFF405F6B)
    val ReadGreen = Color(0xFF476A53)
    val BookmarkRed = Color(0xFF86504E)

    val DarkInk = Color(0xFFE8E1D7)
    val DarkPaper = Color(0xFF111417)
    val DarkSurface = Color(0xFF191C20)
    val DarkSurfaceVariant = Color(0xFF424A4F)
    val DarkOutline = Color(0xFF8C9499)
}
