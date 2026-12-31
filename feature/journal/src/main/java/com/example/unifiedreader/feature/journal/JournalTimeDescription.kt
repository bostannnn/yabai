package com.example.unifiedreader.feature.journal

import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription

internal fun Modifier.journalTimeDescription(label: String): Modifier =
    if (ShortTimeLabel in label) clearAndSetSemantics {
        contentDescription = label.spokenJournalTime()
    } else this
