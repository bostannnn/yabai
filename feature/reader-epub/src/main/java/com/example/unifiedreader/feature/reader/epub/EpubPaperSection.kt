package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.selectableGroup
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.ReaderPageColor

@Composable
internal fun EpubPaperSection(
    selected: ReaderPageColor,
    onSelected: (ReaderPageColor) -> Unit,
    pageNumbersVisible: Boolean,
    onPageNumbersVisibleChanged: (Boolean) -> Unit,
) {
    Column(Modifier.padding(horizontal = LoopLayout.bookWideInset, vertical = AppLayout.gridGap)) {
        BoxWithConstraints(Modifier.fillMaxWidth().selectableGroup().semantics { contentDescription = "Page colour" }) {
            val scale = LocalDensity.current.fontScale.coerceAtLeast(1f)
            val columns = (maxWidth / (56.dp * scale)).toInt().coerceIn(1, ReaderPageColor.entries.size)
            Column {
                ReaderPageColor.entries.chunked(columns).forEach { row ->
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(LoopLayout.readingLabelGap)) {
                        row.forEach { color ->
                            PaperSample(color, selected == color, { onSelected(color) }, Modifier.weight(1f))
                        }
                        repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
                    }
                }
            }
        }
        Row(
            Modifier.fillMaxWidth().heightIn(min = 57.dp)
                .toggleable(!pageNumbersVisible, role = Role.Switch) { onPageNumbersVisibleChanged(!it) },
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            Text("Hide page numbers", fontWeight = FontWeight(690), modifier = Modifier.weight(1f))
            AppSwitch(checked = !pageNumbersVisible, onCheckedChange = null)
        }
    }
}

@Composable
private fun PaperSample(color: ReaderPageColor, selected: Boolean, onClick: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    val ring = if (selected) Modifier.border(2.dp, colors.action, RoundedCornerShape(LoopLayout.paperSelectionRadius)) else Modifier
    Column(
        modifier.selectable(selected, role = Role.RadioButton, onClick = onClick)
            .padding(vertical = AppLayout.headingGap),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(LoopLayout.readingLabelGap),
    ) {
        Box(
            modifier = Modifier.fillMaxWidth().height(83.dp).then(ring).padding(LoopLayout.readingLabelGap)
                .clip(RoundedCornerShape(LoopLayout.paperSampleRadius)).background(color.colors.page),
            contentAlignment = Alignment.Center,
        ) {
            Text(
                "Aa",
                fontFamily = FontFamily.Serif,
                color = color.colors.text,
                fontSize = 26.sp,
                fontWeight = FontWeight(550),
                modifier = Modifier.clearAndSetSemantics {},
            )
        }
        Text(
            color.label,
            color = if (selected) colors.action else colors.muted,
            fontSize = 13.sp,
            fontWeight = FontWeight(690),
        )
    }
}
