package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LoopLight

/** No numbers, links or unscoped history while the selected page or its Days rows are being built. */
@Composable
internal fun JournalLoadingPanels(modifier: Modifier = Modifier) {
    BoxWithConstraints(modifier.fillMaxWidth().clearAndSetSemantics { contentDescription = "Loading journal" }) {
        val innerWidth = maxWidth - AppLayout.inset * 2
        Column(
            Modifier.verticalScroll(rememberScrollState()),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            JournalPanel(LoopLight.time, beam = true) {
                JournalPanelTitle("Reading time")
                WaitingHours()
            }
            JournalPanel(LoopLight.books) {
                JournalPanelTitle("What you read")
                JournalLoadingCovers(innerWidth)
            }
        }
    }
}
