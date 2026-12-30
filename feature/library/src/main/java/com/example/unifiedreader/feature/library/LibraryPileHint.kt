package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** On the phone this follows the facts. In the pane the number shares the chip's row. */
@Composable
internal fun LibraryPileHint(index: Int, count: Int, wide: Boolean, modifier: Modifier = Modifier) {
    val place = if (wide) {
        Modifier.padding(horizontal = AppLayout.gridGap).height(InProgressHeight).wrapContentHeight()
    } else {
        Modifier.padding(top = AppLayout.headingGap)
    }
    Text(
        "${formatCount(index + 1)} of ${formatCount(count)}",
        modifier = modifier.then(place),
        style = MaterialTheme.typography.labelLarge.copy(
            color = LocalLoopColors.current.coverInk, fontWeight = FontWeight(790),
            fontSize = if (wide) 15.sp else 14.sp, lineHeight = PilePositionLine,
            letterSpacing = (-0.03).em, fontFeatureSettings = "tnum",
        ),
        maxLines = 1,
    )
}

internal val PilePositionLine = 20.sp
