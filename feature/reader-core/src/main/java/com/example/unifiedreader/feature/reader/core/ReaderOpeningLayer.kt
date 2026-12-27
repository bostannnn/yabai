package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.Crossfade
import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.ReaderPageColors
import kotlinx.coroutines.delay

/**
 * Over the book until its first page is there: the cover on the colour the book opens on, the
 * title and author, and a line that moves; a line of words and Back after [ReaderOpeningWordsDelayMillis].
 * It fades into the page. When the book can't open it becomes [ReaderRecovery].
 */
@Composable
internal fun BoxScope.ReaderOpeningLayer(
    state: ReaderOpeningState,
    item: ReadableItem,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    downloadAgain: ReaderDownloadAgain?,
    onBack: () -> Unit,
    navigationActions: ReaderNavigationActions = ReaderNavigationActions(),
) {
    val quiet = LocalReaderStage.current?.isQuiet == true
    val colors = state.colors ?: appReaderPageColors()
    val scope = rememberCoroutineScope()
    val replacement = remember(state, item.id) { ReaderReplacement() }
    if (!LocalAppScreenLeaving.current) {
        DisposableEffect(replacement) { onDispose { replacement.leave() } }
    }
    val back = {
        replacement.leave()
        onBack()
    }
    val awaitingDownload = replacement.status is ReaderOpenStatus.Opening
    val status = replacement.status ?: state.status
    // The book's own colour while it opens; a book that can't open is the app's page, on the app's ground.
    val ground by animateColorAsState(
        if (status is ReaderOpenStatus.Failed) MaterialTheme.colorScheme.background else colors.page,
        AppMotion.effects(), label = "readerOpeningGround",
    )
    AnimatedVisibility(
        visible = status !is ReaderOpenStatus.Open,
        enter = fadeIn(AppMotion.effects()),
        exit = fadeOut(AppMotion.effects()),
        modifier = Modifier.matchParentSize(),
    ) {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .background(if (quiet) colors.page else ground)
                // The page underneath isn't ready for taps yet.
                .pointerInput(Unit) { awaitPointerEventScope { while (true) awaitPointerEvent().changes.forEach { it.consume() } } }
                .testTag(ReaderOpeningLayerTag),
        ) {
            if (quiet) return@Box
            Crossfade(targetState = status as? ReaderOpenStatus.Failed, animationSpec = AppMotion.effects(), label = "readerOpening") { failed ->
                if (failed == null) {
                    ReaderOpeningContent(
                        item = item,
                        colors = colors,
                        step = (status as? ReaderOpenStatus.Opening)?.step ?: ReaderOpeningStep.Opening,
                        cover = cover,
                        wordsAtOnce = awaitingDownload,
                        onBack = back,
                    )
                } else {
                    ReaderFailureActions(
                        state, item, failed.failure, downloadAgain, replacement, back, navigationActions, scope, cover,
                    )
                }
            }
            // Over the book's own toasts while this covers it, as Download again's.
            AppToastHost(modifier = Modifier.matchParentSize())
        }
    }
}

@Composable
private fun ReaderOpeningContent(
    item: ReadableItem,
    colors: ReaderPageColors,
    step: ReaderOpeningStep,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    wordsAtOnce: Boolean,
    onBack: () -> Unit,
) {
    var showWords by remember { mutableStateOf(wordsAtOnce) }
    LaunchedEffect(Unit) {
        delay(ReaderOpeningWordsDelayMillis)
        showWords = true
    }
    Column(
        modifier = Modifier
            .fillMaxSize()
            .padding(horizontal = 32.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        // A little above the middle, where the eye goes first.
        Spacer(modifier = Modifier.weight(0.82f))
        if (cover != null) {
            val compact = currentAppWindowWidth() == AppWindowWidth.Compact
            ReaderOpeningCover(item, cover, if (compact) 112.dp else 132.dp)
        }
        Text(
            text = item.libraryPrimaryText(),
            style = AppBookType.title(item.libraryPrimaryText()).copy(fontSize = 22.sp, lineHeight = 28.sp),
            color = colors.text,
            textAlign = TextAlign.Center,
            maxLines = 3,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.padding(top = 24.dp),
        )
        // The author, or a comic's issue.
        item.librarySecondaryText()?.let { secondLine ->
            Text(
                text = secondLine,
                style = MaterialTheme.typography.bodyMedium,
                color = colors.number,
                textAlign = TextAlign.Center,
                maxLines = 1,
                overflow = TextOverflow.Ellipsis,
                modifier = Modifier.padding(top = 4.dp),
            )
        }
        ReaderOpeningLine(colors = colors, modifier = Modifier.padding(top = 22.dp))
        ReaderOpeningWords(readerOpeningWords(step, item.sourceType), colors, showWords, onBack)
        Spacer(modifier = Modifier.weight(1f))
    }
}

/** What is taking time, and Back. Their room is kept before they [show], so nothing moves when they appear. */
@Composable
private fun ReaderOpeningWords(
    words: String,
    colors: ReaderPageColors,
    show: Boolean,
    onBack: () -> Unit,
) {
    val alpha by animateFloatAsState(if (show) 1f else 0f, AppMotion.effects(), label = "readerOpeningWords")
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Box(modifier = Modifier.height(36.dp), contentAlignment = Alignment.Center) {
            if (show) {
                Text(
                    text = words,
                    style = MaterialTheme.typography.labelLarge,
                    color = colors.number,
                    modifier = Modifier.alpha(alpha).semantics { liveRegion = LiveRegionMode.Polite },
                )
            }
        }
        Box(modifier = Modifier.height(48.dp), contentAlignment = Alignment.Center) {
            if (show) {
                AppTextButton(
                    onClick = onBack,
                    modifier = Modifier.alpha(alpha),
                    colors = AppButtonDefaults.textColors(colors.text),
                ) { Text("Back") }
            }
        }
    }
}

/** A 120 dp line whose brighter third slides across every 1.2 s. */
@Composable
private fun ReaderOpeningLine(
    colors: ReaderPageColors,
    modifier: Modifier = Modifier,
) {
    val line = modifier.width(120.dp).height(3.dp).clip(RoundedCornerShape(2.dp))
    if (!android.animation.ValueAnimator.areAnimatorsEnabled()) {
        Box(line.background(colors.text.copy(alpha = 0.4f)))
        return
    }
    val transition = rememberInfiniteTransition(label = "readerOpeningLine")
    val position by transition.animateFloat(
        initialValue = -ReaderOpeningLineSegment,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(durationMillis = 1_200, easing = LinearEasing), RepeatMode.Restart),
        label = "readerOpeningLinePosition",
    )
    Box(
        modifier = line
            .background(colors.text.copy(alpha = 0.12f))
            .drawBehind {
                val start = (position * size.width).coerceAtLeast(0f)
                val end = ((position + ReaderOpeningLineSegment) * size.width).coerceAtMost(size.width)
                if (end > start) {
                    drawRoundRect(
                        color = colors.text.copy(alpha = 0.55f),
                        topLeft = Offset(start, 0f),
                        size = Size(end - start, size.height),
                        cornerRadius = CornerRadius(size.height / 2f),
                    )
                }
            },
    )
}

/** The app's own background and text, for a reader that hasn't said its colours. */
@Composable
internal fun appReaderPageColors(): ReaderPageColors {
    val scheme = MaterialTheme.colorScheme
    return remember(scheme) {
        ReaderPageColors(page = scheme.background, text = scheme.onBackground, number = scheme.outline, raised = scheme.surfaceContainerHigh)
    }
}

internal const val ReaderOpeningWordsDelayMillis = 600L
private const val ReaderOpeningLineSegment = 0.34f

const val ReaderOpeningLayerTag = "reader-opening"
const val ReaderErrorTag = "reader-error"

/** The book's cover, [width] wide and half as tall again. */
@Composable
internal fun ReaderOpeningCover(item: ReadableItem, cover: @Composable (ReadableItem, Modifier) -> Unit, width: Dp) {
    val coverShape = RoundedCornerShape(6.dp)
    cover(
        item,
        Modifier
            .size(width = width, height = width * 1.5f)
            .shadow(10.dp, coverShape)
            .clip(coverShape),
    )
}
