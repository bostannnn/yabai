package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.Composable
import com.example.unifiedreader.feature.reader.core.ReaderControlIcon
import com.example.unifiedreader.feature.reader.core.ReaderDockSeek
import com.example.unifiedreader.feature.reader.core.ReaderLoopDock
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun EpubDock(
    progress: Double,
    position: String,
    chapterMarks: List<Float>,
    onPreview: (Float?) -> Unit,
    onSeek: (Float) -> Unit,
    onContents: () -> Unit,
    onHighlights: (() -> Unit)?,
    // Null until the book's last page shows: a tick within reach on every page finished books by accident.
    onFinish: (() -> Unit)?,
    isRightToLeft: Boolean,
) {
    val colors = LocalLoopColors.current
    ReaderLoopDock {
        ReaderControlIcon(LoopIcons.List, "Table of contents", onContents)
        if (onHighlights != null) ReaderControlIcon(AppIcons.Highlights, "Highlights", onHighlights)
        ReaderDockSeek(
            buildEpubPercentLabel(progress), position, progress.toFloat(), isRightToLeft, onPreview, onSeek,
            chapterMarks = chapterMarks,
        )
        if (onFinish != null) ReaderControlIcon(LoopIcons.ActionCheck, "Finish book", onFinish, tint = colors.action)
    }
}
