package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.graphics.vector.PathParser
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.LoopViewTab
import com.example.unifiedreader.ui.components.readerTabLight
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The title shortens at large text sizes to keep Done in reach. */
@Composable
fun ReaderSettingsHeader(onDone: () -> Unit, modifier: Modifier = Modifier) {
    val title = if (LocalDensity.current.fontScale > 1.4f) "Settings" else "Reading settings"
    AppPanelHeader(title = title, modifier = modifier, prominent = true) {
        AppTextButton(
            onClick = onDone,
            modifier = Modifier.semantics { contentDescription = "Close" },
        ) {
            Text("Done", fontWeight = FontWeight.Bold, fontSize = 15.sp)
            Icon(LoopIcons.ActionCheck, null, Modifier.padding(start = AppLayout.headingGap).size(16.dp))
        }
    }
}

/** Keep the tab light still as long labels scroll across it. */
@Composable
fun ReaderSettingsTabs(
    labels: List<String>,
    selectedIndex: Int,
    onSelected: (Int) -> Unit,
    modifier: Modifier = Modifier,
    arrangement: Arrangement.Horizontal = Arrangement.spacedBy(AppLayout.inset),
) {
    Row(
        modifier = modifier.fillMaxWidth().padding(horizontal = LoopLayout.bookWideInset)
            .readerTabLight().horizontalScroll(rememberScrollState()).selectableGroup(),
        horizontalArrangement = arrangement,
    ) {
        labels.forEachIndexed { index, label ->
            LoopViewTab(
                label = label,
                selected = index == selectedIndex,
                onClick = { onSelected(index) },
                modifier = Modifier.padding(horizontal = LoopLayout.segmentInset),
            )
        }
    }
}

@Composable
fun ReaderChoiceLabel(text: String, modifier: Modifier = Modifier) {
    Text(text, modifier = modifier, style = MaterialTheme.typography.labelLarge, color = LocalLoopColors.current.muted)
}

/** The graphic track grows with the words when the reader enlarges text. */
@Composable
fun <T> ReaderIconChoices(
    label: String,
    options: List<T>,
    selected: T,
    onSelected: (T) -> Unit,
    optionLabel: (T) -> String,
    optionIcon: (T) -> ImageVector,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        ReaderChoiceLabel(label)
        AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
            options.forEach { option ->
                AppSegment(
                    selected = selected == option,
                    onClick = { onSelected(option) },
                    modifier = if (LocalDensity.current.fontScale <= 1.2f) Modifier.heightIn(max = 48.dp) else Modifier,
                    label = {
                        Row(
                            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
                            verticalAlignment = Alignment.CenterVertically,
                        ) {
                            Icon(optionIcon(option), contentDescription = null, modifier = Modifier.size(18.dp))
                            Text(optionLabel(option))
                        }
                    },
                )
            }
        }
    }
}

/** At large text sizes two diagrams per row leave room for their names. */
@Composable
fun <T> ReaderDiagramChoices(
    label: String,
    options: List<T>,
    selected: T,
    onSelected: (T) -> Unit,
    optionLabel: (T) -> String,
    optionIcon: @Composable (T) -> ImageVector,
    modifier: Modifier = Modifier,
) {
    val columns = if (LocalDensity.current.fontScale > 1.15f) 2 else 4
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        ReaderChoiceLabel(label)
        options.chunked(columns).forEach { choices ->
            AppSegmentedRow(graphic = true, modifier = Modifier.fillMaxWidth()) {
                choices.forEach { choice ->
                    AppSegment(
                        selected = selected == choice,
                        onClick = { onSelected(choice) },
                        label = { Text(optionLabel(choice)) },
                        icon = { Icon(optionIcon(choice), contentDescription = null) },
                        modifier = Modifier.heightIn(min = 76.dp),
                    )
                }
            }
        }
    }
}

/** Short text choices share a continuous track. */
@Composable
fun <T> ReaderTrackChoices(
    label: String,
    options: List<T>,
    selected: T,
    onSelected: (T) -> Unit,
    optionLabel: (T) -> String,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        ReaderChoiceLabel(label)
        AppSegmentedRow(Modifier.fillMaxWidth()) {
            options.forEach { option ->
                AppSegment(
                    selected = selected == option,
                    onClick = { onSelected(option) },
                    label = { Text(optionLabel(option)) },
                    modifier = Modifier.heightIn(min = 44.dp),
                )
            }
        }
    }
}

@Composable
fun ReaderPageTurnChoices(
    selected: PageTurnStyle,
    onSelected: (PageTurnStyle) -> Unit,
    modifier: Modifier = Modifier,
) {
    ReaderIconChoices(
        "Page turn", PageTurnStyle.entries, selected, onSelected,
        optionLabel = { it.label },
        optionIcon = { if (it == PageTurnStyle.Slide) LoopIcons.SlideY else LoopIcons.CurlY },
        modifier = modifier,
    )
}

/** The switch describes hiding the numbers, while the preference records visibility. */
@Composable
fun ReaderHidePageNumbersRow(
    visible: Boolean,
    onVisibleChanged: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier.fillMaxWidth().heightIn(min = 57.dp)
            .toggleable(!visible, role = Role.Switch) { onVisibleChanged(!it) },
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text("Hide page numbers", fontWeight = FontWeight(690), modifier = Modifier.weight(1f))
        AppSwitch(checked = !visible, onCheckedChange = null)
    }
}

const val ReaderAutoPath = "M12 4H34V32H12ZM17 24L23 11L29 24M19 20H27"
const val ReaderSinglePath = "M12 4H34V32H12ZM17 11H29M17 16H29M17 21H25"
const val ReaderSpreadPath = "M4 5H42V31H4ZM23 5V31M9 12H18M9 17H18M28 12H37M28 17H37"

/** Keep the prototype's view box so page layouts line up across readers. */
@Composable
fun readerDiagram(name: String, path: String): ImageVector {
    val ink = LocalLoopColors.current.onBackground
    return remember(name, path, ink) {
        ImageVector.Builder(name, 42.dp, 34.dp, 46f, 36f)
            .addPath(PathParser().parsePathString(path).toNodes(), stroke = SolidColor(ink), strokeLineWidth = 1.5f)
            .build()
    }
}
