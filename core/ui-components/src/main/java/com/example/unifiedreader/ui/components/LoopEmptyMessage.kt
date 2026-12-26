package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Nothing to list, on a page or in a sheet: what is missing, one plain sentence of what to try, and the one step that
 * brings the books back.
 */
@Composable
fun LoopEmptyMessage(title: String, body: String, modifier: Modifier = Modifier, action: @Composable () -> Unit = {}) {
    val colors = LocalLoopColors.current
    Column(
        modifier.widthIn(max = 370.dp).fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Text(
            title, Modifier.semantics { heading(); liveRegion = LiveRegionMode.Polite },
            color = colors.onBackground, textAlign = TextAlign.Center,
            style = MaterialTheme.typography.headlineMedium, fontWeight = FontWeight.ExtraBold,
            fontSize = 29.sp, lineHeight = 34.sp, letterSpacing = (-1.9).sp,
        )
        Text(
            body, color = colors.muted, textAlign = TextAlign.Center, style = MaterialTheme.typography.bodyLarge,
            fontSize = 15.sp, lineHeight = 23.sp, letterSpacing = (-0.2).sp, fontWeight = FontWeight(570),
        )
        action()
    }
}
