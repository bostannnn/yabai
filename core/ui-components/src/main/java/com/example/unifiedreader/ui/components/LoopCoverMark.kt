package com.example.unifiedreader.ui.components

import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.unit.dp

val LoopCoverScrim = Color(0xDF0E1016)

/** Keep the mark legible on artwork independently of the page palette. */
@Composable
fun LoopCoverMark(
    description: String,
    modifier: Modifier = Modifier,
    content: @Composable () -> Unit,
) {
    AppBadge(
        modifier = modifier.clearAndSetSemantics { contentDescription = description },
        shape = RoundedCornerShape(6.dp),
        color = LoopCoverScrim,
        contentColor = Color.White,
        content = content,
    )
}
