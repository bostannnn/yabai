package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.text.BasicText
import androidx.compose.foundation.text.TextAutoSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** On the phone this follows the facts. In the pane the number shares the chip's row. */
@Composable
internal fun LibraryPileHint(index: Int, count: Int, wide: Boolean, modifier: Modifier = Modifier) {
    val position = "${formatCount(index + 1)} of ${formatCount(count)}"
    val ink = LocalLoopColors.current.coverInk
    val number = MaterialTheme.typography.labelLarge.copy(
        color = ink, fontWeight = FontWeight(790), fontSize = if (wide) 15.sp else 14.sp,
        letterSpacing = (-0.03).em, fontFeatureSettings = "tnum",
    )
    if (wide) {
        Column(modifier.fillMaxWidth().padding(horizontal = AppLayout.gridGap)) {
            Text(position, Modifier.height(InProgressHeight).wrapContentHeight(), style = number, maxLines = 1)
            PileOrderLine(wide, Modifier.fillMaxWidth().padding(top = AppLayout.headingGap))
        }
    } else {
        val gap = LoopLayout.bookActionTopInset
        Row(
            modifier.padding(top = AppLayout.headingGap, start = AppLayout.headingGap, end = AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(gap),
        ) {
            Text(position, style = number, maxLines = 1)
            PileOrderLine(wide, Modifier.drawBehind {
                drawLine(ink.copy(alpha = 0.33f), Offset.Zero, Offset(0f, size.height))
            }.padding(start = gap))
        }
    }
}

@Composable
private fun PileOrderLine(wide: Boolean, modifier: Modifier = Modifier) {
    BasicText(
        "Your reading order’s next book comes first.\nThen your latest reads across all devices.",
        modifier,
        style = MaterialTheme.typography.labelMedium.copy(
            color = LocalLoopColors.current.coverInk.copy(alpha = 0.89f),
            fontWeight = FontWeight.SemiBold, letterSpacing = 0.sp,
            textAlign = if (wide) TextAlign.Center else TextAlign.Start, lineHeight = 1.33.em,
        ),
        maxLines = 2,
        autoSize = TextAutoSize.StepBased(minFontSize = 9.sp, maxFontSize = if (wide) 14.sp else 12.sp),
    )
}
