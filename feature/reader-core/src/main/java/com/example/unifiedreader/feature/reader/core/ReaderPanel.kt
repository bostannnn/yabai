package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.ui.components.AppAdaptiveSheet
import com.example.unifiedreader.ui.components.AppFloatingPanelPlacement
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetScope

/** A modal reader panel uses the reader's measured bar clearances only on wide windows. */
@Composable
fun ReaderPanel(
    visible: Boolean,
    placement: AppFloatingPanelPlacement,
    width: Dp,
    slot: ReaderPanelSlot,
    modifier: Modifier = Modifier,
    onDismissRequest: () -> Unit = slot.dismissPanel,
    testTag: String? = null,
    fitContent: Boolean = placement == AppFloatingPanelPlacement.TopEnd,
    expandable: Boolean = false,
    content: @Composable AppSideSheetScope.() -> Unit,
) {
    if (!visible) return
    AppAdaptiveSheet(
        onDismissRequest = onDismissRequest,
        modifier = modifier,
        options = AppSheetOptions(
            width = width,
            placement = placement,
            maxBottomHeight = slot.sheetMaxHeight,
            wideInsets = slot.wideInsets,
            fitContent = fitContent,
            expandable = expandable,
            immersive = true,
            testTag = testTag,
        ),
        content = content,
    )
}
