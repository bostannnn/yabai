package com.example.unifiedreader.ui.components

import androidx.compose.ui.unit.dp

/** Sizes of the settings pages and the first launch, from Loop. */
object LoopSettingsLayout {
    /** A source's mark: its icon on a tile of its own colour. */
    val sourceMark = 44.dp

    /** A first-launch choice: tall enough to be the page's subject. */
    val choiceMinHeight = 88.dp

    /** The sign-in form, and every page of the first launch that is one column. */
    val formWidth = 480.dp

    /** The first launch's two columns together, and what stands at their end. */
    val startWidth = 960.dp
    val startActionsWidth = 440.dp

    /** The covers that show what a source holds: a row on its page, a fan where they are the picture. */
    val previewCoverWidth = 84.dp
    val fanCoverWidth = 58.dp
    val statementCoverWidth = 104.dp

    /** The mark beside "Yabai". */
    val brandIcon = 28.dp

    /** The cover cache's ticks. */
    val meterHeight = 24.dp
    val meterGap = 3.dp
}
