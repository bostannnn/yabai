package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Equal shares of the available width. A last fact on its own gets the whole line. */
@Composable
fun AppFactRow(facts: List<AppFact>, modifier: Modifier = Modifier) {
    if (facts.isEmpty()) return
    BoxWithConstraints(modifier.fillMaxWidth()) {
        val scale = LocalDensity.current.fontScale
        val width = maxWidth
        val rows = remember(facts, width, scale) { facts.chunked(factColumns(facts.size, width, scale)) }
        Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            rows.forEach { row ->
                Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                    row.forEach { fact -> Fact(fact, Modifier.weight(1f)) }
                }
            }
        }
    }
}

@Composable
private fun Fact(fact: AppFact, modifier: Modifier = Modifier) {
    Column(modifier.semantics(mergeDescendants = true) {}) {
        Text(
            fact.value,
            style = MaterialTheme.typography.titleMedium.copy(
                fontWeight = FontWeight.ExtraBold, fontSize = 17.sp, lineHeight = 21.sp,
                letterSpacing = (-0.04).em, fontFeatureSettings = "tnum",
            ),
        )
        Text(fact.name, style = MaterialTheme.typography.labelSmall, color = LocalLoopColors.current.muted)
    }
}

internal fun factColumns(count: Int, width: Dp, fontScale: Float): Int {
    val required = FactWidth * fontScale * count + AppLayout.headingGap * (count - 1)
    return if (fontScale >= LargeFactScale || width < required) minOf(count, 2) else count
}

private val FactWidth = 84.dp
private const val LargeFactScale = 1.3f
