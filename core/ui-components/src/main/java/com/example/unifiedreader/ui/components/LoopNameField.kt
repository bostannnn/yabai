package com.example.unifiedreader.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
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

/** One end of a range as the number itself, large enough to read across the sheet. Digits only are the caller's rule. */
@Composable
fun LoopNumberField(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    onDone: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    var focused by remember { mutableStateOf(false) }
    val style = MaterialTheme.typography.headlineMedium.copy(
        color = colors.onBackground, fontSize = 31.sp, lineHeight = 39.sp, letterSpacing = (-1.6).sp,
        fontWeight = FontWeight(740), fontFeatureSettings = "tnum",
    )
    Column(modifier) {
        Text(label, Modifier.clearAndSetSemantics {}, color = colors.muted, style = MaterialTheme.typography.labelLarge)
        BasicTextField(
            value = value,
            onValueChange = onValueChange,
            singleLine = true,
            modifier = Modifier.fillMaxWidth().onFocusChanged { focused = it.isFocused }
                .semantics { contentDescription = label },
            textStyle = style,
            cursorBrush = SolidColor(colors.action),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Number, imeAction = ImeAction.Done),
            keyboardActions = KeyboardActions(onDone = { onDone() }),
            decorationBox = { input ->
                Box(Modifier.fillMaxWidth().heightIn(min = 52.dp), contentAlignment = Alignment.CenterStart) {
                    if (value.isEmpty()) Text(placeholder, style = style, color = colors.muted, maxLines = 1)
                    input()
                }
            },
        )
        Box(Modifier.fillMaxWidth().height(1.dp).background(if (focused) colors.action else colors.hair))
    }
}
