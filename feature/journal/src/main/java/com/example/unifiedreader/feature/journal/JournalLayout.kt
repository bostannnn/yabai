package com.example.unifiedreader.feature.journal

import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowHeight

private val JournalTwoColumnMinWidth = 880.dp

/** A tall panel must clear the floating dock before the next panel can cover it. */
internal fun journalPileViewport(height: Dp, dockInset: Dp): Dp = (height - dockInset).coerceAtLeast(0.dp)

internal fun journalWide(width: Dp, height: AppWindowHeight, fontScale: Float): Boolean =
    width >= JournalTwoColumnMinWidth && height != AppWindowHeight.Compact && fontScale <= LargeFontScale

/** In K, deal alternate panels into the two piles after skipping the ones with no data. */
internal fun journalLayout(month: Boolean, wide: Boolean, present: Set<JournalSlot>): List<JournalSlot> = buildList {
    add(JournalSlot.WhenYouRead)
    add(JournalSlot.ReadingDays)
    add(JournalSlot.Rhythm)
    add(JournalSlot.Sittings)
    add(JournalSlot.Ratings)
    if (!wide) add(JournalSlot.Pages)
    add(JournalSlot.WhatYouRead)
    add(JournalSlot.Finished)
    if (wide) add(JournalSlot.Pages)
    if (!month) add(JournalSlot.TimeByMonth)
    add(JournalSlot.MostRead)
    add(JournalSlot.Lists)
}.filter { it in present }
