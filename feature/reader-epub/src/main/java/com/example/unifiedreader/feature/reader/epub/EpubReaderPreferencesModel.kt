package com.example.unifiedreader.feature.reader.epub

import java.util.Locale
import kotlin.math.abs
import kotlin.math.roundToInt

/** The "Pages" choice: the orientation default plus the three fixed layouts. */
internal enum class EpubPagesChoice(
    val label: String,
    val layoutMode: EpubReaderLayoutMode?,
) {
    Auto("Auto", null),
    Scroll("Scroll", EpubReaderLayoutMode.Scroll),
    Page("Page", EpubReaderLayoutMode.SinglePage),
    Spread("Spread", EpubReaderLayoutMode.DoublePage),
}

internal fun epubPagesChoice(
    useOrientationLayoutDefault: Boolean,
    layoutMode: EpubReaderLayoutMode,
): EpubPagesChoice = if (useOrientationLayoutDefault) {
    EpubPagesChoice.Auto
} else {
    EpubPagesChoice.entries.first { it.layoutMode == layoutMode }
}

/** Panel wording for the typography mode: "Original" reads better as what it is, the book's own styling. */
internal fun epubTypographyModeLabel(mode: EpubTypographyMode): String = when (mode) {
    EpubTypographyMode.Original -> "Book's own"
    EpubTypographyMode.Custom -> "Custom"
}

/** Segment labels short enough for three in a 220 dp control; the row label says "Alignment". */
internal fun epubTextAlignLabel(align: EpubReaderTextAlign): String = when (align) {
    EpubReaderTextAlign.Default -> "Auto"
    EpubReaderTextAlign.Start -> "Left"
    EpubReaderTextAlign.Justify -> "Justify"
}

internal const val EpubFontSizeMin = 0.5
internal const val EpubFontSizeMax = 2.0
internal const val EpubLegacyFontSizeMax = 2.4
internal const val EpubFontSizeStops = 29
internal const val EpubLineHeightStops = 21
internal const val EpubTypeStep = 0.05
private const val StepsPerUnit = 20

/** Work in integer ticks so the 5% and 0.05 settings survive a save and reload exactly. */
internal fun stepEpubFontSize(value: Double, direction: Int): Double {
    val ticks = (value * StepsPerUnit).roundToInt() + direction.coerceIn(-1, 1)
    return (ticks.toDouble() / StepsPerUnit).coerceIn(EpubFontSizeMin, EpubFontSizeMax)
}

internal fun canStepEpubFontSize(value: Double, direction: Int): Boolean =
    if (direction > 0) value < EpubFontSizeMax else value > EpubFontSizeMin

/** One step of a spacing setting: what the reader reads ("Wide") and what Readium gets. */
internal data class EpubStep(
    val label: String,
    val value: Double,
)

/** The step closest to [value], for a value saved between steps. */
internal fun List<EpubStep>.nearest(value: Double): EpubStep = minBy { step -> abs(step.value - value) }

// Readium's page margins are a multiple of its side gutter: 100, 120 and 160 dp of side space on an 800 dp page.
internal val EpubMarginSteps = listOf(EpubStep("Normal", 1.0), EpubStep("Narrow", 0.5), EpubStep("Wide", 2.0))

// Space between paragraphs, in rem.
internal val EpubParagraphSpacingSteps = listOf(
    EpubStep("Small", 0.5),
    EpubStep("None", 0.0),
    EpubStep("Medium", 1.0),
    EpubStep("Large", 1.5),
)

// A paragraph's first-line indent, in em.
internal val EpubParagraphIndentSteps = listOf(
    EpubStep("None", 0.0),
    EpubStep("Small", 1.0),
    EpubStep("Medium", 2.0),
    EpubStep("Large", 3.0),
)

internal const val EpubLineHeightMin = 1.1
internal const val EpubLineHeightMax = 2.2

internal fun snapEpubLineHeight(value: Double): Double =
    ((value * StepsPerUnit).roundToInt().toDouble() / StepsPerUnit).coerceIn(EpubLineHeightMin, EpubLineHeightMax)

internal fun formatEpubLineHeight(value: Double): String = String.format(Locale.getDefault(), "%.2f", value)
