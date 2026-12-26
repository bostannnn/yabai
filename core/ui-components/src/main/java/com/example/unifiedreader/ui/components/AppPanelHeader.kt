package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The first row of every panel and sheet: an optional back arrow (for a second page inside the
 * panel), the title and an optional subtitle, optional [actions], and an optional close button.
 * Back and Close sit in the same places on every sheet. A sheet whose content starts with its own
 * title (a book's page, a journal day) passes no [title] and keeps only the buttons.
 */
@Composable
fun AppPanelHeader(
    title: String?,
    modifier: Modifier = Modifier,
    subtitle: String? = null,
    onBack: (() -> Unit)? = null,
    onClose: (() -> Unit)? = null,
    backContentDescription: String = "Back",
    closeContentDescription: String = "Close",
    compactTop: Boolean = false,
    prominent: Boolean = false,
    // What the title is about, right after it: the covers a filter leaves.
    beside: (@Composable () -> Unit)? = null,
    actions: @Composable RowScope.() -> Unit = {},
) {
    val raised = LocalSheetPresented.current
    val large = prominent && !raised
    Row(
        modifier = modifier
            .leadsSheet(LocalSheetMotion.current)
            .fillMaxWidth()
            .padding(
                start = if (onBack != null) 16.dp else AppPanelHeaderDefaults.horizontalPadding,
                end = if (onClose != null) 16.dp else AppPanelHeaderDefaults.horizontalPadding,
                top = when {
                    compactTop -> 0.dp
                    raised && currentAppWindowWidth() != AppWindowWidth.Compact -> 14.dp
                    else -> AppPanelHeaderDefaults.topPadding
                },
                bottom = AppPanelHeaderDefaults.bottomPadding,
            ),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        if (onBack != null) {
            LoopIconButton(LoopIcons.Left, backContentDescription, onBack, style = LoopIconStyle.Plain)
        }
        Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            if (title != null) {
                Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap), verticalAlignment = Alignment.CenterVertically) {
                    Text(
                        text = title,
                        style = MaterialTheme.typography.titleLarge.copy(
                            fontSize = if (large) 26.sp else 21.sp,
                            lineHeight = if (large) 31.sp else 26.sp, letterSpacing = (-0.8).sp,
                        ),
                        fontWeight = FontWeight(780),
                        maxLines = 1,
                        overflow = TextOverflow.Ellipsis,
                        modifier = Modifier.weight(1f, fill = false).semantics { heading() },
                    )
                    beside?.invoke()
                }
            }
            if (subtitle != null) {
                Text(
                    text = subtitle,
                    style = MaterialTheme.typography.labelMedium,
                    color = MaterialTheme.colorScheme.onSurfaceVariant,
                    maxLines = 2,
                    overflow = TextOverflow.Ellipsis,
                )
            }
        }
        actions()
        if (onClose != null) {
            LoopIconButton(LoopIcons.Close, closeContentDescription, onClose, iconSize = 17.dp, surfaceSize = 36.dp)
        }
    }
}

object AppPanelHeaderDefaults {
    val horizontalPadding = 22.dp
    val topPadding = 7.dp
    val bottomPadding = 7.dp
}
