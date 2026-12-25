package com.example.unifiedreader.feature.navigation

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppReorderHandleIcon
import com.example.unifiedreader.ui.components.AppSettingsGroup
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appReorderableItem
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.components.movedItem
import com.example.unifiedreader.ui.components.rememberAppReorderState
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The sources' order, for the rail and the drawer, as a drag-to-reorder list. */
@Composable
fun DrawerOrderSettingsGroup(
    sourceOrder: List<SourceType>,
    onSourceOrderChanged: (List<SourceType>) -> Unit,
    modifier: Modifier = Modifier,
    summaries: Map<SourceType, String> = emptyMap(),
) {
    Column(
        modifier = modifier,
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        Text(
            text = "Your library sources appear in this order.",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
        AppSettingsGroup {
            // Rows render from this local copy so consecutive moves in one drag build on each
            // other even before the app state round-trips.
            var order by remember(sourceOrder) { mutableStateOf(sourceOrder) }
            fun move(fromIndex: Int, toIndex: Int) {
                val next = order.movedItem(fromIndex, toIndex)
                order = next
                onSourceOrderChanged(next)
            }
            val reorderState = rememberAppReorderState(::move)
            val hasRoomForMark = hasRoomForSourceMark()
            order.forEachIndexed { index, sourceType ->
                key(sourceType) {
                    if (index > 0) AppSettingsRowDivider()
                    AppSettingsRow(
                        title = sourceType.displayName(),
                        supporting = summaries[sourceType],
                        modifier = Modifier.appReorderableItem(reorderState, index),
                        leading = {
                            SourcePlace(index + 1)
                            if (hasRoomForMark) SourceMark(sourceType)
                        },
                        trailing = {
                            if (order.size > 1) {
                                SourceMoveButtons(sourceType, index, order.lastIndex, ::move)
                                AppReorderHandleIcon(reorderState, index, sourceType.displayName())
                            }
                        },
                    )
                }
            }
        }
    }
}

/** Larger text on a phone needs the mark's room for the name, which would break in the middle of a word. */
@Composable
private fun hasRoomForSourceMark(): Boolean =
    LocalDensity.current.fontScale <= LargeFontScale || currentAppWindowWidth() == AppWindowWidth.Expanded

private const val LargeFontScale = 1.3f

/** "01": where the source stands. The row's leading slot overhangs its line, so the number steps back onto it. */
@Composable
private fun SourcePlace(place: Int) {
    Text(
        text = place.toString().padStart(2, '0'),
        style = MaterialTheme.typography.labelMedium,
        color = LocalLoopColors.current.muted,
        modifier = Modifier.padding(start = AppLayout.headingGap),
    )
}

@Composable
private fun SourceMoveButtons(source: SourceType, index: Int, lastIndex: Int, move: (Int, Int) -> Unit) {
    AppIconButton(enabled = index > 0, onClick = { move(index, index - 1) }) {
        Icon(AppIcons.ArrowUpward, contentDescription = "Move ${source.displayName()} up")
    }
    AppIconButton(enabled = index < lastIndex, onClick = { move(index, index + 1) }) {
        Icon(AppIcons.ArrowDownward, contentDescription = "Move ${source.displayName()} down")
    }
}
