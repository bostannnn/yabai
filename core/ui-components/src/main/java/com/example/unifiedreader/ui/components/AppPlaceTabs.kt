package com.example.unifiedreader.ui.components

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.platform.LocalViewConfiguration
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The scrolling places in Lists and the Journal. A count belongs to its tab's spoken label. */
@Composable
fun AppPlaceTabs(tabs: List<AppPlaceTab>, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val minimum = LocalViewConfiguration.current.minimumTouchTargetSize.height
    Row(
        modifier.horizontalScroll(rememberScrollState()).selectableGroup(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        tabs.forEach { tab ->
            Text(
                tab.text, maxLines = 1,
                color = if (tab.selected) colors.action else colors.muted,
                fontWeight = FontWeight.Bold,
                modifier = Modifier.selectable(tab.selected, role = Role.Tab, onClick = tab.onClick)
                    .heightIn(min = minimum)
                    .drawBehind {
                        if (tab.selected) {
                            val stroke = LoopLayout.segmentInset.toPx()
                            drawLine(colors.action, Offset(0f, size.height), Offset(size.width, size.height), stroke)
                        }
                    }.padding(horizontal = AppLayout.headingGap, vertical = LoopLayout.tabVerticalInset),
            )
        }
    }
}
