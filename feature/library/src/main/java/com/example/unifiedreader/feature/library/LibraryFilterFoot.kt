package com.example.unifiedreader.feature.library

import androidx.compose.animation.animateContentSize
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryFilterPanel
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSheetLabel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

private val FootPadding = 12.dp

/** On a list's behalf the panel ends with its own two buttons, docked or not. */
@Composable
internal fun LibraryFilterListFoot(mode: LibraryFilterListMode) {
    Row(
        modifier = Modifier.fillMaxWidth().padding(AppLayout.inset),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        AppTextButton(onClick = mode.onCancel, modifier = Modifier.height(LibraryFilterSheetButtonHeight)) {
            Text(text = mode.cancelLabel, fontWeight = FontWeight.SemiBold)
        }
        AppButton(
            onClick = { mode.onPrimary(mode.title) },
            enabled = mode.primaryEnabled,
            modifier = Modifier.weight(1f).height(LibraryFilterSheetButtonHeight),
        ) {
            Text(text = mode.primaryLabel, fontWeight = FontWeight.SemiBold)
        }
    }
}

/** The sheet's own foot: Save as list where it is offered, and the button that shows the books. */
@Composable
internal fun LibraryFilterSheetFoot(shownCount: Int, onSaveAsList: (() -> Unit)?, onClose: () -> Unit) {
    val colors = LocalLoopColors.current
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .padding(horizontal = AppLayout.inset, vertical = FootPadding)
            .animateContentSize(AppMotion.spatial()),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        if (onSaveAsList != null) {
            Text(
                text = "Save as list keeps these filters, so the list changes as your library does.",
                style = MaterialTheme.typography.bodySmall,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
        Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            if (onSaveAsList != null) {
                AppTonalButton(
                    onClick = {
                        onSaveAsList()
                        onClose()
                    },
                    modifier = Modifier.weight(1f).height(LibraryFilterSheetButtonHeight),
                ) {
                    Text(text = "Save as list", fontWeight = FontWeight.SemiBold)
                }
            }
            AppButton(
                onClick = onClose,
                colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
                modifier = Modifier.weight(1f).height(LibraryFilterSheetButtonHeight),
            ) {
                Text(text = libraryFilterShowButtonLabel(shownCount), fontWeight = FontWeight.SemiBold)
            }
        }
    }
}

/** A section none of whose values is left under the other filters: it keeps its place and says so. */
@Composable
internal fun LibraryFilterNothingSection(panel: LibraryFilterPanel) {
    Column(modifier = Modifier.fillMaxWidth()) {
        AppSheetLabel(text = panel.label)
        Text(
            text = "None with these filters",
            style = MaterialTheme.typography.bodyMedium,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(horizontal = AppLayout.inset).padding(bottom = AppLayout.headingGap),
        )
    }
}
