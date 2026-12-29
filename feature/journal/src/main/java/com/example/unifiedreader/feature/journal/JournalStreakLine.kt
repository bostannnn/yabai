package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
internal fun JournalStreakLine(streak: JournalStreak, modifier: Modifier = Modifier) {
    Row(
        modifier.fillMaxWidth().padding(top = AppLayout.gridGap).semantics(mergeDescendants = true) {},
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        val style = MaterialTheme.typography.bodyMedium
        Text(streak.label, Modifier.weight(1f), style = style, color = LocalLoopColors.current.muted)
        Text(streak.value, Modifier.weight(1f), style = style, fontWeight = FontWeight.Bold, textAlign = TextAlign.End)
    }
}
