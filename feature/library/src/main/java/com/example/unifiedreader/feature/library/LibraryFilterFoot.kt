package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.followsSheet

/** On a list's behalf the panel ends with its own two actions, docked or not. */
@Composable
internal fun LibraryFilterListFoot(mode: LibraryFilterListMode) {
    FilterFoot(
        quiet = FootAction(mode.cancelLabel, mode.onCancel),
        primary = FootAction(mode.primaryLabel, { mode.onPrimary(mode.title) }, LoopIcons.Check, mode.primaryEnabled),
    )
}

/** The sheet's own foot: Save as list where it is offered, and the button that shows the books. */
@Composable
internal fun LibraryFilterSheetFoot(shownCount: Int, onSaveAsList: (() -> Unit)?, onClose: () -> Unit) {
    FilterFoot(
        quiet = onSaveAsList?.let { save ->
            FootAction("Save as list", {
                save()
                onClose()
            })
        },
        primary = FootAction(libraryFilterShowButtonLabel(shownCount), onClose),
    )
}

/** Docked filters show the books as you pick, so all that is left to do with them is keeping them. */
@Composable
internal fun DockedSaveFooter(filterState: LibraryFilterState, onSave: (() -> Unit)?) {
    if (onSave == null || filterState.isEmpty) return
    LoopSecondaryAction("Save as list", onSave, Modifier.fillMaxWidth().footPadding())
}

@Composable
internal fun FilterDetailDone(onDone: () -> Unit) {
    val focus = LocalFocusManager.current
    LoopPrimaryAction(
        "Done", LoopIcons.Check, modifier = Modifier.fillMaxWidth().padding(AppLayout.inset),
        onClick = {
            focus.clearFocus()
            onDone()
        },
    )
}

private class FootAction(
    val label: String,
    val onClick: () -> Unit,
    val icon: ImageVector = LoopIcons.Next,
    val enabled: Boolean = true,
)

/** The quiet action beside the main one, or under it once the text no longer fits side by side. */
@Composable
private fun FilterFoot(quiet: FootAction?, primary: FootAction) {
    val foot = Modifier.fillMaxWidth().footPadding().followsSheet()
    if (LocalDensity.current.fontScale > LargeText) {
        Column(foot, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            LoopPrimaryAction(primary.label, primary.icon, primary.onClick, Modifier.fillMaxWidth(), primary.enabled)
            if (quiet != null) LoopSecondaryAction(quiet.label, quiet.onClick, Modifier.fillMaxWidth())
        }
    } else {
        Row(foot, horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap), verticalAlignment = Alignment.CenterVertically) {
            if (quiet != null) LoopSecondaryAction(quiet.label, quiet.onClick, Modifier.width(IntrinsicSize.Max))
            LoopPrimaryAction(primary.label, primary.icon, primary.onClick, Modifier.weight(1f), primary.enabled)
        }
    }
}

private fun Modifier.footPadding() = padding(horizontal = AppLayout.inset, vertical = AppLayout.gridGap)

private const val LargeText = 1.15f
