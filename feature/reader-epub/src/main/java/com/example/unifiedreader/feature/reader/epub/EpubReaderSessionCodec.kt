@file:OptIn(ExperimentalReadiumApi::class)

package com.example.unifiedreader.feature.reader.epub

import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.core.enumValueOrNull
import com.example.unifiedreader.ui.theme.ReaderPageColor
import org.json.JSONObject
import org.readium.r2.navigator.epub.EpubPreferences
import org.readium.r2.navigator.preferences.Color as ReadiumColor
import org.readium.r2.navigator.preferences.ColumnCount
import org.readium.r2.navigator.preferences.FontFamily
import org.readium.r2.navigator.preferences.Spread
import org.readium.r2.navigator.preferences.TextAlign
import org.readium.r2.navigator.preferences.Theme
import org.readium.r2.shared.ExperimentalReadiumApi
import org.readium.r2.shared.publication.Locator

internal const val EpubTypographyModeKey = "epub.typographyMode"
internal const val EpubFontFamilyKey = "epub.fontFamily"
internal const val EpubFontSizeKey = "epub.fontSize"
internal const val EpubLineHeightKey = "epub.lineHeight"
internal const val EpubPageMarginsKey = "epub.pageMargins"
internal const val EpubParagraphSpacingKey = "epub.paragraphSpacing"
internal const val EpubParagraphIndentKey = "epub.paragraphIndent"
internal const val EpubTextAlignKey = "epub.textAlign"
internal const val EpubThemeKey = "epub.theme"
internal const val EpubThemeOverrideKey = "epub.themeOverride"
internal const val EpubLayoutModeKey = "epub.layoutMode"
internal const val EpubLayoutOverrideKey = "epub.layoutOverride"
internal const val EpubPageTurnStyleKey = "epub.pageTurn"

internal data class EpubReaderPreferences(
    val typographyMode: EpubTypographyMode = EpubTypographyMode.Custom,
    val fontFamily: EpubReaderFontFamily = EpubReaderFontFamily.Serif,
    val fontSize: Double = 1.0,
    val lineHeight: Double = 1.45,
    val pageMargins: Double = 1.0,
    val paragraphSpacing: Double = 0.5,
    val paragraphIndent: Double = 0.0,
    val textAlign: EpubReaderTextAlign = EpubReaderTextAlign.Default,
    val theme: ReaderPageColor = ReaderPageColor.Paper,
    // Whether the book has its own page colour; without, it opens on the last one picked in any book.
    val themeOverride: Boolean = false,
    val layoutMode: EpubReaderLayoutMode = EpubReaderLayoutMode.Scroll,
    val layoutModeOverride: Boolean = false,
    val pageTurnStyle: PageTurnStyle = PageTurnStyle.Slide,
)

internal fun restoreEpubPreferences(
    session: ReaderSessionSnapshot?,
): EpubReaderPreferences {
    val preferences = session?.preferences.orEmpty()
    val defaults = EpubReaderPreferences()
    return EpubReaderPreferences(
        typographyMode = preferences[EpubTypographyModeKey]
            ?.enumValueOrNull<EpubTypographyMode>()
            ?: EpubTypographyMode.Custom,
        fontFamily = preferences[EpubFontFamilyKey]
            ?.enumValueOrNull<EpubReaderFontFamily>()
            ?: EpubReaderFontFamily.Serif,
        fontSize = preferences[EpubFontSizeKey]
            ?.toDoubleOrNull()
            ?.takeIf(Double::isFinite)
            ?.coerceIn(EpubFontSizeMin, EpubLegacyFontSizeMax)
            ?: defaults.fontSize,
        // Values saved by the sliders before 9.6 snap to the steps the settings now offer.
        lineHeight = preferences[EpubLineHeightKey]
            ?.toDoubleOrNull()
            ?.takeIf(Double::isFinite)
            ?.let(::snapEpubLineHeight)
            ?: defaults.lineHeight,
        pageMargins = preferences[EpubPageMarginsKey]
            ?.toDoubleOrNull()
            ?.takeIf(Double::isFinite)
            ?.let { EpubMarginSteps.nearest(it).value }
            ?: defaults.pageMargins,
        paragraphSpacing = preferences[EpubParagraphSpacingKey]
            ?.toDoubleOrNull()
            ?.takeIf(Double::isFinite)
            ?.let { EpubParagraphSpacingSteps.nearest(it).value }
            ?: defaults.paragraphSpacing,
        paragraphIndent = preferences[EpubParagraphIndentKey]
            ?.toDoubleOrNull()
            ?.takeIf(Double::isFinite)
            ?.let { EpubParagraphIndentSteps.nearest(it).value }
            ?: defaults.paragraphIndent,
        textAlign = preferences[EpubTextAlignKey]
            ?.enumValueOrNull<EpubReaderTextAlign>()
            ?: EpubReaderTextAlign.Default,
        theme = preferences[EpubThemeKey]
            ?.let(::readerPageColorOrNull)
            ?: ReaderPageColor.Paper,
        themeOverride = preferences[EpubThemeOverrideKey]
            ?.toBooleanStrictOrNull()
            ?: false,
        layoutMode = preferences[EpubLayoutModeKey]
            ?.enumValueOrNull<EpubReaderLayoutMode>()
            ?: EpubReaderLayoutMode.Scroll,
        layoutModeOverride = preferences[EpubLayoutOverrideKey]
            ?.toBooleanStrictOrNull()
            ?: false,
        pageTurnStyle = preferences[EpubPageTurnStyleKey]
            ?.enumValueOrNull<PageTurnStyle>()
            ?: PageTurnStyle.Slide,
    )
}

internal fun buildEpubPreferencesMap(
    preferences: EpubReaderPreferences,
): Map<String, String> = mapOf(
    EpubTypographyModeKey to preferences.typographyMode.name,
    EpubFontFamilyKey to preferences.fontFamily.name,
    EpubFontSizeKey to preferences.fontSize.toString(),
    EpubLineHeightKey to preferences.lineHeight.toString(),
    EpubPageMarginsKey to preferences.pageMargins.toString(),
    EpubParagraphSpacingKey to preferences.paragraphSpacing.toString(),
    EpubParagraphIndentKey to preferences.paragraphIndent.toString(),
    EpubTextAlignKey to preferences.textAlign.name,
    EpubThemeKey to preferences.theme.name,
    EpubThemeOverrideKey to preferences.themeOverride.toString(),
    EpubLayoutModeKey to preferences.layoutMode.name,
    EpubLayoutOverrideKey to preferences.layoutModeOverride.toString(),
    EpubPageTurnStyleKey to preferences.pageTurnStyle.name,
)

internal fun EpubReaderPreferences.toNavigatorPreferences(): EpubPreferences = EpubPreferences(
    fontFamily = if (typographyMode == EpubTypographyMode.Custom) {
        fontFamily.toReadiumFontFamily()
    } else {
        null
    },
    fontSize = fontSize.takeIf { typographyMode == EpubTypographyMode.Custom },
    lineHeight = lineHeight.takeIf { typographyMode == EpubTypographyMode.Custom },
    pageMargins = pageMargins.takeIf { typographyMode == EpubTypographyMode.Custom },
    paragraphSpacing = paragraphSpacing.takeIf { typographyMode == EpubTypographyMode.Custom },
    paragraphIndent = paragraphIndent.takeIf { typographyMode == EpubTypographyMode.Custom },
    textAlign = textAlign.toReadiumTextAlign().takeIf { typographyMode == EpubTypographyMode.Custom },
    scroll = layoutMode == EpubReaderLayoutMode.Scroll,
    columnCount = when (layoutMode) {
        EpubReaderLayoutMode.Scroll -> ColumnCount.AUTO
        EpubReaderLayoutMode.SinglePage -> ColumnCount.ONE
        EpubReaderLayoutMode.DoublePage -> ColumnCount.TWO
    },
    publisherStyles = typographyMode == EpubTypographyMode.Original,
    spread = when (layoutMode) {
        EpubReaderLayoutMode.DoublePage -> Spread.ALWAYS
        EpubReaderLayoutMode.Scroll,
        EpubReaderLayoutMode.SinglePage,
        -> Spread.NEVER
    },
    // Readium's theme sets its light or dark defaults (links, selection); the page and text are ours.
    theme = if (theme.colors.isLight) Theme.LIGHT else Theme.DARK,
    backgroundColor = ReadiumColor(theme.colors.page.toArgb()),
    textColor = ReadiumColor(theme.colors.text.toArgb()),
)

internal fun ReaderProgressSnapshot.toReadiumLocator(): Locator? {
    if (locatorType != LocatorType.CFI) return null
    val serialized = cfi ?: return null
    return deserializeLocator(serialized)
}

internal fun buildReaderLocator(
    locator: Locator,
    page: Int? = locator.locations.position,
): ReaderLocator = ReaderLocator(
    locatorType = LocatorType.CFI,
    page = page,
    cfi = locator.toJSON().toString(),
    percent = locator.locations.totalProgression ?: locator.locations.progression,
)

internal fun deserializeLocator(
    serialized: String,
): Locator? = runCatching {
    Locator.Companion.fromJSON(JSONObject(serialized))
}.getOrNull()

// Kavita keeps an EPUB position only as a reading-order (spine) index, so the saved locator
// carries the index alongside Readium's own locations.
private const val ReadingOrderIndexKey = "readingOrderIndex"

internal fun Locator.withReadingOrderIndex(
    index: Int?,
): Locator {
    if (index == null || index < 0) return this
    return copy(
        locations = locations.copy(
            otherLocations = locations.otherLocations + (ReadingOrderIndexKey to index),
        ),
    )
}

/** The reading-order (spine) index in a locator the EPUB reader saved, if it has one. */
fun epubReadingOrderIndexOf(
    serializedLocator: String?,
): Int? {
    if (serializedLocator.isNullOrBlank()) return null
    return runCatching {
        JSONObject(serializedLocator).optJSONObject("locations")
            ?.takeIf { locations -> locations.has(ReadingOrderIndexKey) }
            ?.getInt(ReadingOrderIndexKey)
    }.getOrNull()?.takeIf { it >= 0 }
}

internal enum class EpubTypographyMode(
    override val label: String,
) : EpubLabeledOption {
    Original("Original"),
    Custom("Custom"),
}

internal enum class EpubReaderFontFamily(
    override val label: String,
    val readiumName: String,
    val category: EpubReaderFontCategory,
    val previewAssetPath: String? = null,
) : EpubLabeledOption {
    Serif("Serif", FontFamily.SERIF.name, EpubReaderFontCategory.System),
    Sans("Sans", "Manrope", EpubReaderFontCategory.System, "manrope.ttf"),
    Monospace("Monospace", FontFamily.MONOSPACE.name, EpubReaderFontCategory.System),
    OpenDyslexic(
        "OpenDyslexic", FontFamily.OPEN_DYSLEXIC.name, EpubReaderFontCategory.Accessibility,
        "readium/fonts/OpenDyslexic-Regular.otf",
    ),
    AccessibleDfa(
        "AccessibleDfA", FontFamily.ACCESSIBLE_DFA.name, EpubReaderFontCategory.Accessibility,
        "readium/readium-css/fonts/AccessibleDfA.otf",
    ),
    IaWriterDuospace(
        "iA Writer Duospace", FontFamily.IA_WRITER_DUOSPACE.name, EpubReaderFontCategory.Reader,
        "readium/readium-css/fonts/iAWriterDuospace-Regular.ttf",
    ),
    AtkinsonHyperlegible(
        "Atkinson Hyperlegible",
        "Atkinson Hyperlegible",
        EpubReaderFontCategory.Accessibility,
        "fonts/atkinson-hyperlegible/AtkinsonHyperlegible-Regular.ttf",
    ),
    Literata("Literata", "Literata", EpubReaderFontCategory.Reader, "fonts/literata/Literata-Variable.ttf"),
    SourceSerif4(
        "Source Serif 4",
        "Source Serif 4",
        EpubReaderFontCategory.Reader,
        "fonts/source-serif-4/SourceSerif4-Variable.ttf",
    ),
    LibreBaskerville(
        "Libre Baskerville",
        "Libre Baskerville",
        EpubReaderFontCategory.Reader,
        "fonts/libre-baskerville/LibreBaskerville-Variable.ttf",
    ),
    CrimsonPro("Crimson Pro", "Crimson Pro", EpubReaderFontCategory.Reader, "fonts/crimson-pro/CrimsonPro-Variable.ttf"),
    CormorantGaramond(
        "Cormorant Garamond",
        "Cormorant Garamond",
        EpubReaderFontCategory.Reader,
        "fonts/cormorant-garamond/CormorantGaramond-Variable.ttf",
    ),
    Merriweather("Merriweather", "Merriweather", EpubReaderFontCategory.Reader, "fonts/merriweather/Merriweather-Variable.ttf"),
}

internal fun EpubReaderFontFamily.toReadiumFontFamily(): FontFamily = FontFamily(readiumName)

internal enum class EpubReaderFontCategory(
    val sectionLabel: String,
) {
    System("Publisher and system"),
    Accessibility("Accessibility"),
    Reader("Reader fonts"),
}

internal enum class EpubReaderTextAlign(
    override val label: String,
) : EpubLabeledOption {
    Default("Default"),
    Start("Left"),
    Justify("Justified"),
}

internal fun EpubReaderTextAlign.toReadiumTextAlign(): TextAlign? = when (this) {
    EpubReaderTextAlign.Default -> null
    EpubReaderTextAlign.Start -> TextAlign.START
    EpubReaderTextAlign.Justify -> TextAlign.JUSTIFY
}

internal enum class EpubReaderLayoutMode(
    override val label: String,
) : EpubLabeledOption {
    Scroll("Scroll"),
    SinglePage("Page"),
    DoublePage("Spread"),
}
