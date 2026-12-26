package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.example.unifiedreader.core.model.LibraryFilterFacets
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryPageHistogram
import com.example.unifiedreader.core.model.LibraryPageRange
import com.example.unifiedreader.feature.library.tags.bookCountLabel
import com.example.unifiedreader.ui.components.AppHistogram
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppRangeSlider
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetSectionEnd
import com.example.unifiedreader.ui.components.AppSliderScale
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopNumberField
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Length as a page inside Filters. Four plain lengths first, since "a short one" is what is mostly meant; then the exact
 * bounds, large enough to read across the sheet, and the view's lengths over a slider with two handles. The handles
 * snap to [com.example.unifiedreader.core.model.LibraryPageStops]; the range applies when a drag ends, and a typed
 * bound on Done or when its field loses focus. While some books have no page count, a switch keeps them in.
 */
@Composable
internal fun LibraryLengthPage(
    state: LibraryFilterState,
    facets: LibraryFilterFacets,
    shownCount: Int,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    onBack: () -> Unit,
    onClose: () -> Unit,
) {
    val focus = LocalFocusManager.current
    val histogram = facets.pages
    val change = { range: LibraryPageRange? -> onFilterStateChanged(state.copy(pages = range)) }
    Column {
        AppPanelHeader(
            title = LibraryFilterPanel.Pages.sectionLabel, onBack = onBack, backContentDescription = "Back to filters",
            onClose = onClose, closeContentDescription = "Close filters",
        ) {
            if (state.pages != null) {
                AppTextButton(onClick = {
                    focus.clearFocus()
                    change(null)
                }) { Text("Clear") }
            }
        }
        Column(
            Modifier.weight(1f, fill = false).fillMaxWidth().verticalScroll(rememberScrollState()).padding(top = AppLayout.headingGap),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            LengthChoices(state, histogram, onFilterStateChanged)
            ExactLength(state.pages, histogram, shownCount, change)
            if (histogram.unknown > 0 || state.pages?.includeUnknown == true) {
                UnknownLengthRow(state.pages, histogram.unknown, change)
            } else {
                AppSheetSectionEnd()
            }
        }
    }
}

@Composable
private fun LengthChoices(state: LibraryFilterState, histogram: LibraryPageHistogram, onChange: (LibraryFilterState) -> Unit) {
    val options = remember(state, histogram) {
        val picked = libraryLengthBuckets(state.pages).orEmpty()
        LibraryLengthBucket.entries.map { bucket ->
            LibraryFilterChipOption(
                key = bucket.name, label = bucket.label, count = bucket.count(histogram), selected = bucket in picked,
                toggled = state.copy(pages = libraryLengthRangeToggling(state.pages, bucket)),
            )
        }
    }
    LibraryFacetButtons(options, onChange)
}

@Composable
private fun ExactLength(
    range: LibraryPageRange?,
    histogram: LibraryPageHistogram,
    shownCount: Int,
    onRangeChanged: (LibraryPageRange?) -> Unit,
) {
    // The handles while they move, and after a drag until the filter comes back with its range.
    var dragPositions by remember { mutableStateOf<ClosedFloatingPointRange<Float>?>(null) }
    LaunchedEffect(range) { dragPositions = null }
    val positions = dragPositions ?: libraryPageSliderPositions(range)
    val shownRange = dragPositions?.let { libraryPageRangeAt(it, range) } ?: range
    Column(
        Modifier.fillMaxWidth().padding(horizontal = AppLayout.inset),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap)) {
            LibraryPageBoundField(
                label = "Minimum",
                placeholder = "0",
                bound = shownRange?.min,
                onCommit = { min -> onRangeChanged(libraryPageRange(min, range?.max, range?.includeUnknown ?: false)) },
                modifier = Modifier.weight(1f),
            )
            LibraryPageBoundField(
                label = "Maximum",
                placeholder = "Any",
                bound = shownRange?.max,
                onCommit = { max -> onRangeChanged(libraryPageRange(range?.min, max, range?.includeUnknown ?: false)) },
                modifier = Modifier.weight(1f),
            )
        }
        AppHistogram(
            counts = histogram.bars, highlighted = libraryPageHighlightedBars(positions),
            modifier = Modifier.padding(top = AppLayout.gridGap),
        )
        AppRangeSlider(
            values = positions,
            onValuesChange = { moved -> dragPositions = snapLibraryPagePositions(positions, moved) },
            valueRange = 0f..LibraryPagePositionEnd.toFloat(),
            onValueChangeFinished = {
                dragPositions?.let { finished ->
                    val picked = libraryPageRangeAt(finished, range)
                    if (picked != range) onRangeChanged(picked)
                }
            },
        )
        AppSliderScale(marks = LibraryPageScaleMarks)
        Text(
            bookCountLabel(shownCount), Modifier.fillMaxWidth().semantics { liveRegion = LiveRegionMode.Polite },
            color = LocalLoopColors.current.action, textAlign = TextAlign.Center,
            style = MaterialTheme.typography.labelLarge, fontWeight = FontWeight.Bold,
        )
    }
}

@Composable
private fun UnknownLengthRow(range: LibraryPageRange?, unknown: Int, onRangeChanged: (LibraryPageRange?) -> Unit) {
    val included = range?.includeUnknown == true
    AppSettingsRow(
        title = "Include unknown length",
        supporting = libraryUnknownLengthText(unknown),
        // Nothing is left out while every length is in.
        enabled = range != null,
        onClick = { range?.let { onRangeChanged(it.copy(includeUnknown = !included)) } },
        showChevron = false,
        trailing = { AppSwitch(checked = included, onCheckedChange = null, enabled = range != null) },
    )
}

/** One bound of the range: digits only; it applies on Done or when the field loses focus. */
@Composable
private fun LibraryPageBoundField(
    label: String,
    placeholder: String,
    bound: Int?,
    onCommit: (Int?) -> Unit,
    modifier: Modifier = Modifier,
) {
    val focusManager = LocalFocusManager.current
    var text by remember(bound) { mutableStateOf(bound?.toString().orEmpty()) }
    var focused by remember { mutableStateOf(false) }
    LoopNumberField(
        label = label, value = text, placeholder = placeholder,
        onValueChange = { typed -> text = libraryPageBoundInput(typed) },
        onDone = { focusManager.clearFocus() },
        modifier = modifier.onFocusChanged { state ->
            if (focused && !state.hasFocus) {
                val typed = parseLibraryPageBound(text)
                if (typed != bound) onCommit(typed)
            }
            focused = state.hasFocus
        },
    )
}
