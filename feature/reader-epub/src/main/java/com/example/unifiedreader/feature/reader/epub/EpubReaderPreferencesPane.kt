package com.example.unifiedreader.feature.reader.epub

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.reader.core.ReaderSettingsHeader
import com.example.unifiedreader.feature.reader.core.ReaderSettingsTabs
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appScreenTransform
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.ReaderPageColor

/**
 * Text, Spacing, Page and Layout share a single adaptive sheet. The font picker is a nested route.
 */
@Composable
internal fun ColumnScope.EpubPreferencesPaneContent(
    typographyMode: EpubTypographyMode,
    fontFamily: EpubReaderFontFamily,
    fontSize: Double,
    lineHeight: Double,
    pageMargins: Double,
    paragraphSpacing: Double,
    paragraphIndent: Double,
    textAlign: EpubReaderTextAlign,
    theme: ReaderPageColor,
    layoutMode: EpubReaderLayoutMode,
    useOrientationLayoutDefault: Boolean,
    pageTurnStyle: PageTurnStyle,
    pageNumbersVisible: Boolean,
    selectedTab: EpubPreferencesTab,
    isFontPickerOpen: Boolean,
    onDismissRequest: () -> Unit,
    onSelectedTabChanged: (EpubPreferencesTab) -> Unit,
    onFontPickerOpenChanged: (Boolean) -> Unit,
    onTypographyModeChanged: (EpubTypographyMode) -> Unit,
    onFontFamilyChanged: (EpubReaderFontFamily) -> Unit,
    onFontSizeChanged: (Double) -> Unit,
    onLineHeightChanged: (Double) -> Unit,
    onPageMarginsChanged: (Double) -> Unit,
    onParagraphSpacingChanged: (Double) -> Unit,
    onParagraphIndentChanged: (Double) -> Unit,
    onTextAlignChanged: (EpubReaderTextAlign) -> Unit,
    onThemeChanged: (ReaderPageColor) -> Unit,
    onLayoutModeChanged: (EpubReaderLayoutMode) -> Unit,
    onUseOrientationLayoutDefault: () -> Unit,
    onPageTurnStyleChanged: (PageTurnStyle) -> Unit,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
) {
    val layoutDirection = LocalLayoutDirection.current
    val density = LocalDensity.current
    // Keep the tabs pinned across all four sections, including shorter publisher and paper settings.
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val height = if (isFontPickerOpen || density.fontScale > 1.15f) 602.dp else 514.dp
    // The font picker is one level deeper: it slides in from the end and back out, as a settings page does.
    AnimatedContent(
        targetState = isFontPickerOpen,
        modifier = if (compact) Modifier.fillMaxHeight() else Modifier.height(height),
        transitionSpec = {
            appScreenTransform(
                if (targetState) AppScreenTransition.Forward else AppScreenTransition.Backward,
                layoutDirection,
                density,
            )
        },
        label = "epubFontPicker",
    ) { fontPickerOpen ->
        Column(Modifier.fillMaxHeight()) {
            if (fontPickerOpen) {
                AppPanelHeader(
                    title = "Font",
                    prominent = true,
                    onBack = { onFontPickerOpenChanged(false) },
                    onClose = onDismissRequest,
                )
                Column(
                    modifier = Modifier
                        .weight(1f, fill = false)
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = AppLayout.inset)
                        .padding(bottom = AppLayout.inset),
                ) {
                    EpubFontPicker(
                        selected = fontFamily,
                        onSelected = { selectedFontFamily ->
                            onFontFamilyChanged(selectedFontFamily)
                            onFontPickerOpenChanged(false)
                        },
                    )
                }
            } else {
                ReaderSettingsHeader(onDismissRequest)
                ReaderSettingsTabs(
                    labels = EpubPreferencesTab.entries.map { it.label },
                    selectedIndex = selectedTab.ordinal,
                    onSelected = { onSelectedTabChanged(EpubPreferencesTab.entries[it]) },
                    arrangement = Arrangement.SpaceBetween,
                )
                // Keep the header and tabs stationary while switching scrollable sections.
                AnimatedContent(
                    targetState = selectedTab,
                    modifier = Modifier.weight(1f),
                    transitionSpec = { fadeIn(AppMotion.effects()) togetherWith fadeOut(AppMotion.effects()) },
                    label = "epubPreferencesTab",
                ) { tab ->
                    Column(
                        modifier = Modifier
                            .verticalScroll(rememberScrollState())
                            .padding(bottom = AppLayout.gridGap),
                    ) {
                        if (tab == EpubPreferencesTab.Text) {
                            EpubTextSection(
                                typographyMode = typographyMode,
                                fontFamily = fontFamily,
                                fontSize = fontSize,
                                lineHeight = lineHeight,
                                textAlign = textAlign,
                                onTypographyModeChanged = onTypographyModeChanged,
                                onFontPickerRequested = { onFontPickerOpenChanged(true) },
                                onFontSizeChanged = onFontSizeChanged,
                                onLineHeightChanged = onLineHeightChanged,
                                onTextAlignChanged = onTextAlignChanged,
                            )
                        }
                        if (tab == EpubPreferencesTab.Spacing) {
                            EpubSpacingSection(
                                typographyMode = typographyMode,
                                pageMargins = pageMargins,
                                paragraphSpacing = paragraphSpacing,
                                paragraphIndent = paragraphIndent,
                                onPageMarginsChanged = onPageMarginsChanged,
                                onParagraphSpacingChanged = onParagraphSpacingChanged,
                                onParagraphIndentChanged = onParagraphIndentChanged,
                            )
                        }
                        if (tab == EpubPreferencesTab.Page) {
                            EpubPaperSection(
                                selected = theme,
                                onSelected = onThemeChanged,
                                pageNumbersVisible = pageNumbersVisible,
                                onPageNumbersVisibleChanged = onPageNumbersVisibleChanged,
                            )
                        }
                        if (tab == EpubPreferencesTab.Layout) {
                            EpubLayoutSection(
                                layoutMode = layoutMode,
                                useOrientationLayoutDefault = useOrientationLayoutDefault,
                                pageTurnStyle = pageTurnStyle,
                                onLayoutModeChanged = onLayoutModeChanged,
                                onUseOrientationLayoutDefault = onUseOrientationLayoutDefault,
                                onPageTurnStyleChanged = onPageTurnStyleChanged,
                            )
                        }
                    }
                }
            }
        }
    }
}

internal const val EpubPreferencesSheetTag = "epub-preferences-sheet"

internal enum class EpubPreferencesTab(
    override val label: String,
) : EpubLabeledOption {
    Text("Text"),
    Spacing("Spacing"),
    Page("Page"),
    Layout("Layout"),
}
