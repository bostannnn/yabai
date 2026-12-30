package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppColorDots
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppGroupLabel
import com.example.unifiedreader.ui.components.AppHighlightRow
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppMenu
import com.example.unifiedreader.ui.components.AppMenuItem
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.util.Locale
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.publication.Publication

@Composable
internal fun EpubHighlightsSheets(
    highlights: EpubHighlights,
    type: EpubFootnoteType,
    publication: Publication? = null,
    onJump: (Locator) -> Unit,
) {
    when (val panel = highlights.panel) {
        null -> Unit
        HighlightPanel.Book -> HighlightsList(highlights, publication, onJump)
        is HighlightPanel.Editor -> key(panel.mark.id) { HighlightEditor(highlights, panel, type) }
    }
}

@Composable
private fun HighlightsList(highlights: EpubHighlights, publication: Publication?, onJump: (Locator) -> Unit) {
    val marks = highlights.marks
    val groups = highlights.chapters
    val today = remember { LocalDate.now() }
    AppAdaptiveSheet(
        onDismissRequest = highlights::dismiss,
        options = AppSheetOptions(
            immersive = true, placement = AppFloatingPanelPlacement.Start, expandable = marks.isNotEmpty(),
            testTag = "epub-highlights",
        ),
    ) {
        AppPanelHeader(
            "Highlights", beside = { Text(marks.size.toString(), color = LocalLoopColors.current.muted) },
            onClose = { dismiss() },
        )
        LazyColumn(Modifier.weight(1f, fill = false), contentPadding = PaddingValues(bottom = AppLayout.contentBottom)) {
            highlights.notice?.let { notice ->
                item { AppGroupLabel(notice, Modifier.padding(horizontal = AppLayout.inset)) }
            }
            if (marks.isEmpty()) {
                item {
                    Text(
                        "Select text to highlight it.", Modifier.padding(horizontal = AppLayout.inset),
                        color = LocalLoopColors.current.muted,
                    )
                }
            }
            groups.forEach { group ->
                group.title?.let { title -> item { AppSheetLabel(title) } }
                items(group.highlights, key = { it.id }) { mark ->
                    AppSheetDivider()
                    AppHighlightRow(
                        text = mark.passage.text,
                        note = mark.note,
                        metadata = remember(mark, today) { mark.rowMetadata(today) },
                        color = mark.color.palette(),
                        onClick = {
                            val locator = deserializeLocator(mark.passage.locatorJson)
                            if (locator == null || (publication != null && publication.readingOrderIndexOf(locator) == null)) {
                                highlights.reportError("This place isn't in the book any more.")
                            } else {
                                this@AppAdaptiveSheet.dismissThen { onJump(locator) }
                            }
                        },
                    ) {
                        HighlightMenu(mark, highlights) {
                            this@AppAdaptiveSheet.dismissThen { highlights.delete(mark.id) }
                        }
                    }
                }
            }
        }
    }
}

@Composable
private fun HighlightMenu(mark: Annotation, highlights: EpubHighlights, onDelete: () -> Unit) {
    val text = mark.passage.text
    val excerpt = text.take(ExcerptLength) + if (text.length > ExcerptLength) "…" else ""
    var open by remember { mutableStateOf(false) }
    Box {
        AppIconButton(onClick = { open = true }) { Icon(AppIcons.MoreHoriz, "More actions for the highlight “$excerpt”") }
        AppMenu(expanded = open, onDismissRequest = { open = false }) {
            AppMenuItem(
                text = { Text("Edit") },
                leadingIcon = { Icon(AppIcons.Edit, null) },
                onClick = {
                    open = false
                    highlights.open(mark.id)
                },
            )
            AppMenuItem(
                text = { Text("Delete") },
                leadingIcon = { Icon(AppIcons.Delete, null) },
                onClick = {
                    open = false
                    onDelete()
                },
            )
        }
    }
}

@Composable
private fun HighlightEditor(highlights: EpubHighlights, editor: HighlightPanel.Editor, type: EpubFootnoteType) {
    val mark = editor.mark
    val context = LocalContext.current
    val focus = remember { FocusRequester() }
    AppAdaptiveSheet(
        onDismissRequest = highlights::dismiss,
        options = AppSheetOptions(immersive = true, testTag = "epub-highlight-editor"),
    ) {
        AppPanelHeader("Highlight", onClose = { dismiss() })
        Column(
            Modifier.fillMaxWidth().weight(1f, fill = false).imePadding().verticalScroll(rememberScrollState())
                .padding(horizontal = AppLayout.inset).padding(bottom = AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            val size = BaseTextSize * type.fontSize
            Text(
                mark.passage.text, fontFamily = type.fontFamily, fontSize = size.sp,
                lineHeight = (size * type.lineHeight).sp, color = LocalLoopColors.current.onBackground,
            )
            AppColorDots(selected = mark.color.palette(), onSelected = { chosen ->
                val color = AnnotationColor.entries.first { it.palette() == chosen }
                highlights.recolor(mark, color)
            })
            AppTextField(
                value = mark.note.orEmpty(),
                onValueChange = { highlights.edit(mark.id, it) },
                modifier = Modifier.fillMaxWidth().focusRequester(focus),
                label = { Text("Note") }, minLines = 2, maxLines = 5,
            )
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                AppButton(onClick = { context.copyToClipboard(mark.passage.text) }, modifier = Modifier.weight(1f)) {
                    Text("Copy")
                }
                val delete = { highlights.delete(mark.id) }
                AppTextButton(onClick = delete, modifier = Modifier.weight(1f)) {
                    Text("Delete", color = MaterialTheme.colorScheme.error)
                }
            }
            LaunchedEffect(editor.focusNote) { if (editor.focusNote) focus.requestFocus() }
        }
    }
}

internal fun Annotation.rowMetadata(today: LocalDate, zone: ZoneId = ZoneId.systemDefault()): String {
    val day = Instant.ofEpochMilli(createdAtEpochMillis).atZone(zone).toLocalDate()
    val date = when (day) {
        today -> "today"
        today.minusDays(1) -> "yesterday"
        else -> day.format(ShortDate)
    }
    return listOfNotNull(passage.chapterTitle?.takeIf(String::isNotBlank), date).joinToString(" · ")
}

private val ShortDate = DateTimeFormatter.ofPattern("d MMM", Locale.US)
private const val BaseTextSize = 16.0
private const val ExcerptLength = 30
