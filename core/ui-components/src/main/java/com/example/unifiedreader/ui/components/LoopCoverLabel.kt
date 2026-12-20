package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.ui.Alignment
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

// The fallback font's down-arrow has a narrow head and expands the badge's line box.
private val DownloadMark by loopVector("M12 3.5V20.5M5.75 14.25L12 20.5L18.25 14.25", 2.85f)

@Composable
fun LoopCoverLabel(text: String, description: String, modifier: Modifier = Modifier) {
    LoopCoverMark(description, modifier) {
        if (text == "↓") {
            Box(Modifier.size(21.dp), contentAlignment = Alignment.Center) {
                Icon(DownloadMark, contentDescription = null, modifier = Modifier.size(11.dp))
            }
        } else {
            Text(
                text = buildAnnotatedString {
                    append(text.removeSuffix("★"))
                    if (text.endsWith("★")) withStyle(SpanStyle(fontSize = 14.sp)) { append("★") }
                },
                modifier = Modifier.padding(horizontal = 6.dp),
                fontSize = 12.sp,
                fontFamily = FontFamily.SansSerif,
                lineHeight = 21.sp,
                letterSpacing = 0.sp,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
            )
        }
    }
}
