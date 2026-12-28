package com.example.unifiedreader.ui.components

import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import com.example.unifiedreader.ui.theme.AppMotion
import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.clickable
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.text.TextRange
import androidx.compose.ui.text.input.TextFieldValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * The search field: a pill on [containerColor] with a search icon, a placeholder and, once
 * something is typed, a clear button. An accent edge marks an active query. Inside a dialog,
 * which is already `surfaceContainerHigh`, pass [AppSearchFieldDefaults.dialogContainerColor].
 * [trailingContent] sits at the end, before the clear button (a status badge, say).
 *
 * With [onClick] the field is a door rather than a field: it can't be typed in, and a tap calls
 * [onClick] (the library bar's field, which opens the search panel); Clear still clears. [onSearch]
 * is what the keyboard's search key does; without it the key only hides the keyboard. Without
 * [showActiveEdge] an active query draws no accent edge, and without [showClear] there is no Clear
 * (a field that is a panel's own row, whose Close sits beside it).
 */
@Composable
fun AppSearchField(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
    height: Dp = AppSearchFieldDefaults.height,
    containerColor: Color = AppSearchFieldDefaults.containerColor,
    autoFocus: Boolean = false,
    contentDescription: String = placeholder,
    trailingContent: (@Composable () -> Unit)? = null,
    onClick: (() -> Unit)? = null,
    onSearch: (() -> Unit)? = null,
    showActiveEdge: Boolean = true,
    showClear: Boolean = true,
) {
    val colors = LocalLoopColors.current
    val accent = colors.action
    var focused by remember { mutableStateOf(false) }
    val style = MaterialTheme.typography.bodyLarge.copy(fontSize = 15.sp)
    val active = query.isNotEmpty()
    val focusRequester = remember { FocusRequester() }
    val keyboard = LocalSoftwareKeyboardController.current
    LaunchedEffect(autoFocus) {
        if (autoFocus) focusRequester.requestFocus()
    }
    // The caret starts after the words already there, so typing adds to them.
    var value by remember { mutableStateOf(TextFieldValue(query, TextRange(query.length))) }
    if (value.text != query) value = TextFieldValue(query, TextRange(query.length))
    BasicTextField(
        value = value,
        onValueChange = { next ->
            value = next
            if (next.text != query) onQueryChange(next.text)
        },
        modifier = modifier
            .heightIn(min = height)
            .onFocusChanged { focused = it.isFocused }
            .focusRequester(focusRequester)
            .semantics { this.contentDescription = contentDescription },
        enabled = onClick == null,
        singleLine = true,
        textStyle = style.copy(color = colors.onBackground),
        cursorBrush = SolidColor(accent),
        // Autocorrection changes names while they are typed.
        keyboardOptions = KeyboardOptions(autoCorrectEnabled = false, imeAction = ImeAction.Search),
        // Results show as the query is typed; the keyboard's search key only gets it out of the way.
        keyboardActions = KeyboardActions(onSearch = { onSearch?.invoke() ?: keyboard?.hide() }),
        decorationBox = { innerTextField ->
            val shape = CircleShape
            AppPanel(
                modifier = Modifier
                    .fillMaxWidth()
                    .then(
                        if (onClick != null) {
                            Modifier
                                .clip(shape)
                                .clickable(onClickLabel = contentDescription, role = Role.Button, onClick = onClick)
                        } else {
                            Modifier
                        },
                    ),
                shape = shape,
                color = containerColor,
                border = searchBorder(focused, active && showActiveEdge),
            ) {
                Row(
                    modifier = Modifier
                        .fillMaxWidth().heightIn(min = height)
                        .padding(start = 14.dp, end = 2.dp),
                    horizontalArrangement = Arrangement.spacedBy(8.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                    Icon(
                        imageVector = LoopIcons.Search,
                        contentDescription = null,
                        tint = if (active) accent else colors.muted,
                        modifier = Modifier.size(20.dp),
                    )
                    Box(
                        modifier = Modifier.weight(1f),
                        contentAlignment = Alignment.CenterStart,
                    ) {
                        if (query.isEmpty()) {
                            Text(
                                text = placeholder,
                                style = style,
                                color = colors.muted,
                                maxLines = 1,
                                overflow = TextOverflow.Ellipsis,
                            )
                        }
                        innerTextField()
                    }
                    trailingContent?.invoke()
                    AnimatedVisibility(
                        visible = active && showClear,
                        enter = fadeIn(AppMotion.effects()) + scaleIn(AppMotion.spatial(), initialScale = AppMotion.pressedScale),
                        exit = fadeOut(AppMotion.effects()) + scaleOut(AppMotion.spatial(), targetScale = AppMotion.pressedScale),
                    ) {
                        AppIconButton(
                            onClick = { onQueryChange("") },
                            modifier = Modifier.size(height.coerceAtMost(48.dp)),
                        ) {
                            Icon(
                                imageVector = LoopIcons.Close,
                                contentDescription = "Clear search",
                                tint = colors.muted,
                                modifier = Modifier.size(18.dp),
                            )
                        }
                    }
                }
            }
        },
    )
}

@Composable
private fun searchBorder(focused: Boolean, active: Boolean): BorderStroke? = with(LocalLoopColors.current) {
    when {
        focused -> BorderStroke(1.5.dp, action)
        active -> BorderStroke(1.dp, action)
        highContrast -> BorderStroke(1.dp, hair)
        else -> null
    }
}

object AppSearchFieldDefaults {
    val height: Dp = 48.dp

    val containerColor: Color
        @Composable get() = LocalLoopColors.current.soft

    /** One step up from [AppDialogDefaults.containerColor], like the dialog's tonal buttons. */
    val dialogContainerColor: Color
        @Composable get() = MaterialTheme.colorScheme.surfaceContainerHighest
}
