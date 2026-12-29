package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.navigationBars
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.union
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.appGutter

/** Keep validation and server errors inside the scrollable pane, above the retry action. */
@Composable
fun ListEditorFrame(
    saveLabel: String,
    canSave: Boolean,
    onSave: () -> Unit,
    modifier: Modifier = Modifier,
    editor: @Composable () -> Unit,
) {
    // The larger of the keyboard and the system bar: the save action never sits under either.
    Column(modifier.windowInsetsPadding(WindowInsets.ime.union(WindowInsets.navigationBars))) {
        Box(Modifier.weight(1f)) {
            editor()
            AppToastHost(modifier = Modifier.matchParentSize(), aboveNavigationBar = false)
        }
        LoopPrimaryAction(
            label = saveLabel,
            icon = AppIcons.Check,
            onClick = onSave,
            enabled = canSave,
            modifier = Modifier.padding(horizontal = appGutter(), vertical = AppLayout.headingGap),
        )
    }
}
