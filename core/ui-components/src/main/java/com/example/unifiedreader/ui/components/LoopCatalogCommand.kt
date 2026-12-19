package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Independent commands, with a raised surface for the order and an outline for filters. */
@Composable
fun LoopCatalogCommand(
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    raised: Boolean = false,
    active: Boolean = false,
    enabled: Boolean = true,
    onClickLabel: String? = null,
    content: @Composable RowScope.() -> Unit,
) {
    val colors = LocalLoopColors.current
    val shape = RoundedCornerShape(LoopLayout.controlRadius)
    val outline = when {
        colors.highContrast -> Modifier.border(2.dp, colors.onBackground, shape)
        active -> Modifier.border(2.dp, colors.action, shape)
        raised -> Modifier
        else -> Modifier.border(1.dp, colors.muted, shape)
    }
    Row(
        modifier.alpha(if (enabled) 1f else 0.5f)
            .clip(shape)
            .then(if (raised) Modifier.background(colors.raised) else Modifier)
            .then(outline)
            .clickable(enabled = enabled, role = Role.Button, onClickLabel = onClickLabel, onClick = onClick)
            .heightIn(min = 48.dp)
            .padding(horizontal = 12.dp, vertical = AppLayout.headingGap),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}
