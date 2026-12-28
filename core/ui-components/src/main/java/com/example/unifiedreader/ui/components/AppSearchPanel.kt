package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.layout.onGloballyPositioned
import androidx.compose.ui.layout.positionInWindow
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** The host supplies the page's paper and movement. Only the field and Cancel stay above the scrolling results. */
@Composable
fun AppSearchPanel(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    onDismissRequest: () -> Unit,
    modifier: Modifier = Modifier,
    anchor: Rect? = null,
    onSearch: (() -> Unit)? = null,
    beforeTyping: (@Composable () -> Unit)? = null,
    content: LazyListScope.() -> Unit,
) {
    val keyboard = LocalSoftwareKeyboardController.current
    val drag = remember(keyboard) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (source == NestedScrollSource.UserInput && available != Offset.Zero) keyboard?.hide()
                return Offset.Zero
            }
        }
    }
    val gutter = appGutter()
    Column(modifier.fillMaxSize().imePadding().nestedScroll(drag)) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = gutter).searchReveal(anchor),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            AppSearchField(
                query, onQueryChange, placeholder, Modifier.weight(1f),
                autoFocus = true, onSearch = onSearch,
            )
            AppTextButton(
                onClick = onDismissRequest,
                colors = AppButtonDefaults.textColors(contentColor = LocalLoopColors.current.action),
                contentPadding = PaddingValues(start = AppLayout.headingGap),
            ) {
                Text("Cancel", fontSize = 15.sp, fontWeight = FontWeight.Bold, maxLines = 1)
            }
        }
        if (beforeTyping != null && query.isBlank()) {
            beforeTyping()
        } else {
            val state = rememberLazyListState()
            val arrival = remember { Animatable(0f) }
            LaunchedEffect(arrival) { arrival.animateTo(1f, AppMotion.effects()) }
            LaunchedEffect(query) { state.scrollToItem(0) }
            LazyColumn(
                state = state, modifier = Modifier.fillMaxWidth().weight(1f).graphicsLayer { alpha = arrival.value },
                contentPadding = PaddingValues(top = AppLayout.contentTop, bottom = AppLayout.contentBottom),
                content = content,
            )
        }
    }
}

/** Measure the button relative to the row once, before the sheet carries it along. */
@Composable
private fun Modifier.searchReveal(anchor: Rect?): Modifier {
    if (anchor == null) return this
    val from = remember { arrayOfNulls<Rect>(1) }
    val clip = remember { Path() }
    val progress = remember { Animatable(0f) }
    val wide = LocalAppBackLayer.current != null
    LaunchedEffect(progress) {
        progress.animateTo(1f, if (wide) AppMotion.listSlide() else AppMotion.listFold())
    }
    return onGloballyPositioned { row ->
        if (from[0] == null) from[0] = anchor.translate(-row.positionInWindow())
    }.graphicsLayer {
        translationY = (from[0]?.top ?: 0f) * (1f - progress.value)
    }.drawWithContent {
        val button = from[0]
        if (button == null || progress.value >= 1f) {
            drawContent()
        } else {
            val bounds = searchRevealBounds(button, size.width, size.height, progress.value)
            clip.rewind()
            clip.addRoundRect(RoundRect(bounds.left, bounds.top, bounds.right, bounds.bottom, CornerRadius(bounds.height / 2)))
            clipPath(clip) { this@drawWithContent.drawContent() }
        }
    }
}

internal fun searchRevealBounds(button: Rect, width: Float, height: Float, progress: Float): Rect {
    val left = button.left.coerceIn(0f, width) * (1f - progress)
    val right = width - (width - button.right.coerceIn(0f, width)) * (1f - progress)
    return Rect(left, 0f, right, height)
}
