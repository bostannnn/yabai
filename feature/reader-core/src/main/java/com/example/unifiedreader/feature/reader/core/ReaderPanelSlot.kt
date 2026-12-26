package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp

/** Where a reader's panels open: the space between the bars, and how tall a phone sheet may get. */
class ReaderPanelSlot internal constructor(
    /** The bottom sheet's height on phones (see [readerPanelHeight]); unspecified on tablets. */
    val sheetMaxHeight: Dp,
    internal val wideInsets: PaddingValues,
    internal val dismissPanel: () -> Unit,
)

/** Link a custom reader frame to the shared panel layout and the toast clearance above its dock. */
@Composable
fun rememberReaderPanelSlot(
    sheetMaxHeight: Dp,
    bottomClearance: Dp,
    wideInsets: PaddingValues,
    onDismissPanel: () -> Unit,
): ReaderPanelSlot {
    val dockReach = LocalReaderDockReach.current
    DisposableEffect(dockReach) { onDispose { dockReach?.value = 0.dp } }
    SideEffect { dockReach?.value = bottomClearance }
    return ReaderPanelSlot(sheetMaxHeight, wideInsets, onDismissPanel)
}
