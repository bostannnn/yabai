package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.produceState
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.ReadingStatusChoice
import com.example.unifiedreader.ui.components.ReadingStatusPicker
import com.example.unifiedreader.ui.components.ReadingStatusPlacement

internal val LibraryReadingStatus.glyph: ImageVector
    get() = when (this) {
        LibraryReadingStatus.NOT_STARTED -> AppIcons.NotStarted
        LibraryReadingStatus.IN_PROGRESS -> AppIcons.MenuBook
        LibraryReadingStatus.ON_HOLD -> AppIcons.OnHold
        LibraryReadingStatus.DROPPED -> AppIcons.Stop
        LibraryReadingStatus.FINISHED -> AppIcons.Finished
    }

internal val LocalSeriesStatus = compositionLocalOf<Pair<LibraryStatusScope, LibraryStatusActions>?> { null }

/** Book labels and picker availability only. Never feed these values to filters or writes. */
val LocalAcceptedReadingStatus = compositionLocalOf<(String) -> LibraryReadingStatus?> { { null } }

@Composable
internal fun ReadableItem.shownReadingStatus(fallback: LibraryReadingStatus): LibraryReadingStatus =
    if (isSeriesContainer) fallback else LocalAcceptedReadingStatus.current(id) ?: fallback

@Composable
internal fun LibraryStatusPicker(
    scope: LibraryStatusScope,
    actions: LibraryStatusActions,
    modifier: Modifier = Modifier,
    placement: ReadingStatusPlacement = ReadingStatusPlacement.Inline,
    onChosen: () -> Unit = {},
) {
    if (scope.items.isEmpty()) return
    val accepted = LocalAcceptedReadingStatus.current
    fun pending() = scope.items.firstNotNullOfOrNull { accepted(it.id) }
    val overlay = pending()
    val current = overlay?.takeIf { scope.items.size == 1 } ?: scope.current
    fun choice(status: LibraryReadingStatus) = ReadingStatusChoice(status.label, status.glyph, scope.changeCount(status))
    val options = scope.choices(actions.supports).associateBy(::choice)
    ReadingStatusPicker(
        current = current?.let(::choice),
        enabled = overlay == null,
        choices = options.keys.toList(),
        onChoose = { picked ->
            if (pending() != null) return@ReadingStatusPicker
            val status = options.getValue(picked)
            if (LibraryPerfLog.ENABLED) LibraryStatusPerf.tap(picked.changes) { actions.change(scope, status) }
            else actions.change(scope, status)
            onChosen()
        },
        modifier = modifier,
        placement = placement,
        scopeLabel = scope.caption,
        showCounts = scope.items.size > 1,
    )
}

/** Resolve containers only on demand. A stack is a preview and may omit the issues we want to change. */
@Composable
internal fun rememberStatusScope(
    items: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
    actions: LibraryStatusActions,
): LibraryStatusScope? {
    val roots = remember(items) { items.filter { it.isSeriesContainer } }
    if (roots.isEmpty()) return remember(items, progress) { LibraryStatusScope(items, progress) }
    val request = remember(items, progress) { Any() }
    return key(request) {
        val resolved by produceState<LibraryStatusScope?>(null, actions) {
            val series = actions.resolveSeries(roots) ?: return@produceState
            val singles = items.filterNot { it.isSeriesContainer }
            value = if (singles.isEmpty()) series else LibraryStatusScope(
                singles + series.items, series.progress + singles.mapNotNull { item -> progress[item.id]?.let { item.id to it } },
            )
        }
        resolved
    }
}

@Composable
internal fun ItemStatusRow(
    item: ReadableItem,
    context: LibraryItemActionContext,
    inMenu: Boolean,
    modifier: Modifier = Modifier,
    onChosen: () -> Unit = {},
) {
    val scope = rememberStatusScope(listOf(item), context.progressByItemId, context.statusActions)
    if (scope == null || scope.items.isEmpty()) return
    Column(modifier) {
        if (inMenu) AppSheetDivider()
        LibraryStatusPicker(
            scope, context.statusActions,
            placement = if (inMenu) ReadingStatusPlacement.Settings else ReadingStatusPlacement.Options,
            modifier = if (inMenu) Modifier.padding(horizontal = AppLayout.headingGap) else Modifier,
            onChosen = onChosen,
        )
    }
}
