package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/** A single-line title. The caller owns focus requests and draft validation. */
@Composable
fun LoopNameField(label: String, value: String, onValueChange: (String) -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    var focused by remember { mutableStateOf(false) }
    Column(modifier = modifier) {
        Text(label, Modifier.clearAndSetSemantics {}, color = colors.muted, style = MaterialTheme.typography.labelLarge)
        BasicTextField(
            value = value,
            onValueChange = onValueChange,
            singleLine = true,
            modifier = Modifier.fillMaxWidth().onFocusChanged { focused = it.isFocused }
                .semantics { contentDescription = label },
            textStyle = LoopType.title.copy(color = colors.onBackground, fontSize = 28.sp, lineHeight = 34.sp),
            cursorBrush = SolidColor(colors.action),
            decorationBox = { input ->
                Box(Modifier.fillMaxWidth().heightIn(min = 52.dp), contentAlignment = Alignment.CenterStart) { input() }
            },
        )
        Box(Modifier.fillMaxWidth().height(1.dp).background(if (focused) colors.action else colors.hair))
    }
}
