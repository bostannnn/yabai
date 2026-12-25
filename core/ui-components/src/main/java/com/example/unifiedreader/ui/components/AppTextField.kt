package com.example.unifiedreader.ui.components

import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsFocusedAsState
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.ProvideTextStyle
import androidx.compose.material3.TextFieldColors
import androidx.compose.material3.TextFieldDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.semantics.error
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The label stays above the editor when empty, focused or filled. Keep it in the editable semantics node. */
@Composable
fun AppTextField(
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    readOnly: Boolean = false,
    textStyle: TextStyle = TextStyle.Default,
    label: (@Composable () -> Unit)? = null,
    placeholder: (@Composable () -> Unit)? = null,
    leadingIcon: (@Composable () -> Unit)? = null,
    trailingIcon: (@Composable () -> Unit)? = null,
    supportingText: (@Composable () -> Unit)? = null,
    isError: Boolean = false,
    visualTransformation: VisualTransformation = VisualTransformation.None,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    keyboardActions: KeyboardActions = KeyboardActions.Default,
    singleLine: Boolean = false,
    maxLines: Int = if (singleLine) 1 else Int.MAX_VALUE,
    minLines: Int = 1,
    shape: Shape = RoundedCornerShape(if (singleLine) 0.dp else 18.dp),
    colors: TextFieldColors = loopFieldColors(singleLine),
) {
    val source = remember { MutableInteractionSource() }
    val focused by source.collectIsFocusedAsState()
    val ink = when {
        !enabled -> colors.disabledTextColor
        isError -> colors.errorTextColor
        focused -> colors.focusedTextColor
        else -> colors.unfocusedTextColor
    }
    val base = MaterialTheme.typography.bodyLarge.copy(fontSize = if (singleLine) 18.sp else 16.sp)
    BasicTextField(
        value = value, onValueChange = onValueChange,
        modifier = modifier.heightIn(min = 48.dp).semantics { if (isError) error("Invalid input") },
        enabled = enabled, readOnly = readOnly, interactionSource = source,
        textStyle = base.merge(textStyle).copy(color = textStyle.color.takeOrElse { ink }),
        visualTransformation = visualTransformation, keyboardOptions = keyboardOptions, keyboardActions = keyboardActions,
        singleLine = singleLine, maxLines = maxLines, minLines = minLines,
        cursorBrush = SolidColor(if (isError) colors.errorCursorColor else colors.cursorColor),
    ) { editor ->
        Column(verticalArrangement = Arrangement.spacedBy(if (singleLine) 0.dp else AppLayout.headingGap)) {
            if (label != null) FieldLabel(colors, enabled, isError, focused, label)
            // The decorator measures its contents. Forward the editor width even when only a short hint is visible.
            // One height with or without a trailing button, so fields side by side share a baseline and an underline.
            Box(Modifier.fillMaxWidth().heightIn(min = if (singleLine) FieldHeight else 0.dp), propagateMinConstraints = true) {
                TextFieldDefaults.DecorationBox(
                    value = value, innerTextField = editor, enabled = enabled, singleLine = singleLine,
                    visualTransformation = visualTransformation, interactionSource = source, isError = isError,
                    placeholder = placeholder, leadingIcon = leadingIcon, trailingIcon = trailingIcon, supportingText = supportingText,
                    shape = shape, colors = colors,
                    contentPadding = if (singleLine) PaddingValues(top = 7.dp, bottom = 11.dp) else PaddingValues(15.dp),
                )
            }
        }
    }
}

private val FieldHeight = 48.dp

@Composable
private fun FieldLabel(
    colors: TextFieldColors,
    enabled: Boolean,
    isError: Boolean,
    focused: Boolean,
    content: @Composable () -> Unit,
) {
    val tint = when {
        !enabled -> colors.disabledLabelColor
        isError -> colors.errorLabelColor
        focused -> colors.focusedLabelColor
        else -> colors.unfocusedLabelColor
    }
    CompositionLocalProvider(LocalContentColor provides tint) {
        ProvideTextStyle(MaterialTheme.typography.labelLarge.copy(fontWeight = FontWeight.Bold), content)
    }
}

@Composable
private fun loopFieldColors(singleLine: Boolean): TextFieldColors = with(LocalLoopColors.current) {
    val fill = if (singleLine) Color.Transparent else soft
    val rule = if (singleLine || highContrast) onBackground.copy(alpha = if (highContrast) 1f else 0.15f) else Color.Transparent
    TextFieldDefaults.colors(
        focusedTextColor = onBackground, unfocusedTextColor = onBackground, errorTextColor = onBackground,
        focusedContainerColor = fill, unfocusedContainerColor = fill, disabledContainerColor = fill, errorContainerColor = fill,
        focusedLabelColor = if (highContrast) action else muted, unfocusedLabelColor = muted, errorLabelColor = danger,
        focusedIndicatorColor = if (highContrast) action else rule, unfocusedIndicatorColor = rule,
        focusedPlaceholderColor = muted, unfocusedPlaceholderColor = muted,
        cursorColor = action, errorCursorColor = danger, errorIndicatorColor = danger, errorSupportingTextColor = danger,
    )
}
