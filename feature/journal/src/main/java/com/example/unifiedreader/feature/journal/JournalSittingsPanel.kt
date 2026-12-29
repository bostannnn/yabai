package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopLight

@Composable
internal fun JournalSittingsPanel(figures: JournalSittingFigures, modifier: Modifier = Modifier) {
    JournalPanel(light = LoopLight.mostRead, modifier = modifier) {
        JournalPanelTitle("Sittings")
        SittingFigure(figures.typical)
        Column(
            Modifier.padding(top = AppLayout.gridGap),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            figures.groups.forEach { group -> JournalCountRow(group.label, group.count, figures.largest) }
        }
        JournalConclusion(figures.conclusion)
    }
}

/** Give hours plus minutes, or enlarged type, the full width before the label. */
@Composable
private fun SittingFigure(time: String) {
    val label = "a typical sitting"
    if (time.length <= ShortDuration && LocalDensity.current.fontScale <= LargeFontScale) {
        JournalFigure(time, label)
    } else {
        val accent = LocalLoopColors.current.action
        Column(Modifier.semantics(mergeDescendants = true) { heading() }) {
            Text(time, style = journalFigureStyle(34.sp), color = accent)
            Text(label, style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold, color = accent)
        }
    }
}

private const val ShortDuration = 6
