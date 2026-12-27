package com.example.unifiedreader.feature.library

import android.animation.ValueAnimator
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.IntrinsicSize
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentHeight
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.rememberTextMeasurer
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.min
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppCoverPileState
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.coverSecondInk
import com.example.unifiedreader.ui.components.pileRamp
import com.example.unifiedreader.ui.theme.LocalLoopColors
import kotlin.math.abs

/** The words leave early and rise a little while the list comes up. */
@Composable
internal fun PileWordsLayer(page: LibraryFoldPage, content: @Composable BoxScope.() -> Unit) {
    Box(
        Modifier.fillMaxWidth().padding(top = page.metrics.wordsTop).graphicsLayer {
            alpha = 1f - pileRamp(page.fold.pose, WordsLeave, WordsGone)
            translationY = if (ValueAnimator.areAnimatorsEnabled()) -page.fold.scrolled * WordsRise else 0f
            compositingStrategy = CompositingStrategy.ModulateAlpha
        },
        contentAlignment = Alignment.TopCenter,
        content = content,
    )
}

/** Words that go with their cover, faster than it, and are gone before the next ones are there. */
@Composable
internal fun Modifier.sweptWith(pile: AppCoverPileState, index: Int, far: Dp): Modifier {
    val toEnd = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return graphicsLayer {
        val distance = pile.distance(index)
        alpha = 1f - pileRamp(abs(distance), SweepStart, SweepEnd)
        translationX = toEnd * distance * far.toPx()
        compositingStrategy = CompositingStrategy.ModulateAlpha
    }
}

@Composable
internal fun BookWords(words: LibraryPileWords, metrics: LibraryPilePlace, modifier: Modifier = Modifier, details: Boolean = true) {
    val colors = LocalLoopColors.current
    Column(modifier.widthIn(max = WidestWords).fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        Box(Modifier.fillMaxWidth().then(if (metrics.lineRoom == null) Modifier else Modifier.height(metrics.titleLine))) {
            // Unbounded: a hair too little height would leave out the second line.
            PileTitle(words.title, metrics, Modifier.align(Alignment.Center).wrapContentHeight(unbounded = true))
            if (details) Icon(
                AppIcons.MoreHoriz, null,
                Modifier.align(Alignment.TopEnd).padding(end = MoreInset).height(metrics.titleLine).width(MoreIcon),
                tint = colors.coverSecondInk,
            )
        }
        val room = metrics.lineRoom?.let { Modifier.height(it) } ?: Modifier
        Box(room) { if (!metrics.compactWords) words.line?.let { PileLine(it, Modifier.padding(horizontal = WordsInset)) } }
        val width = metrics.factsWidth * LocalDensity.current.fontScale.coerceIn(1f, MostFactsScale)
        PileProgress(words, Modifier.padding(top = metrics.progressGap).width(width).height(ProgressHeight))
        PileFacts(words.facts, metrics)
    }
}

/** One line that gets smaller for a long title; two lines when that isn't enough. */
@Composable
private fun PileTitle(title: String, metrics: LibraryPilePlace, modifier: Modifier = Modifier) {
    val style = pileTitleStyle(metrics.titleSize)
    val measurer = rememberTextMeasurer(cacheSize = 0)
    val room = with(LocalDensity.current) { (min(metrics.width, WidestWords) - TitleInset * 2).toPx() }
    val share = remember(title, room, measurer, style) {
        // Letter spacing is rounded at every size: with no room to spare the last letters would not fit.
        SureToFit * room / measurer.measure(title, style, softWrap = false, maxLines = 1).size.width.coerceAtLeast(1)
    }
    val least = LeastTitle / metrics.titleSize
    val twoLines = !metrics.compactWords && share < least
    Text(
        title, modifier.padding(horizontal = TitleInset),
        style = style.copy(fontSize = (metrics.titleSize * share.coerceIn(least, 1f)).sp, lineHeight = TitleLeading.em)
            // Android measures the dots at the end without the tight spacing, and cuts them off.
            .let { if (twoLines) it.copy(letterSpacing = SmallTracking.em) else it },
        maxLines = if (twoLines) 2 else 1,
        overflow = TextOverflow.Ellipsis,
    )
}

@Composable
private fun pileTitleStyle(size: Float) = MaterialTheme.typography.headlineSmall.copy(
    color = LocalLoopColors.current.coverInk, fontWeight = FontWeight.ExtraBold, fontSize = size.sp,
    lineHeight = TitleLeading.em, letterSpacing = (-0.052).em, textAlign = TextAlign.Center,
)

@Composable
private fun PileLine(text: String, modifier: Modifier = Modifier, lines: Int = 1) {
    Text(
        text, modifier.padding(top = LineGap),
        style = MaterialTheme.typography.bodyMedium.copy(
            color = LocalLoopColors.current.coverSecondInk, fontWeight = FontWeight(650), fontSize = 15.sp, lineHeight = 19.5.sp,
            letterSpacing = (-0.2).sp, textAlign = TextAlign.Center,
        ),
        maxLines = lines, overflow = TextOverflow.Ellipsis,
    )
}

/** How far you are; for an issue the whole series, one part each. */
@Composable
internal fun PileProgress(words: LibraryPileWords, modifier: Modifier = Modifier) {
    val ink = LocalLoopColors.current.coverInk
    val track = ink.copy(alpha = TrackAlpha)
    Spacer(
        modifier.drawBehind {
            // On a short line many parts would be a row of dots: there the series is one line.
            val series = words.series?.takeIf { size.width / it.count >= ShortestPart.toPx() }
            val parts = series?.read ?: listOf(words.series?.overallShare(words.share) ?: words.share)
            val gap = PartGap.toPx()
            val part = (size.width - gap * (parts.size - 1)) / parts.size
            val corner = CornerRadius(size.height / 2)
            parts.forEachIndexed { index, read ->
                val share = if (index == series?.index) words.share else read
                val place = index * (part + gap)
                fun start(width: Float) = if (layoutDirection == LayoutDirection.Ltr) place else size.width - place - width
                drawRoundRect(track, Offset(start(part), 0f), Size(part, size.height), corner)
                val filled = part * share
                if (filled > 0f) drawRoundRect(ink, Offset(start(filled), 0f), Size(filled, size.height), corner)
            }
        },
    )
}

@Composable
private fun PileFacts(facts: List<String>, metrics: LibraryPilePlace, modifier: Modifier = Modifier) {
    val text = @Composable { index: Int, modifier: Modifier ->
        Text(
            facts[index], modifier,
            style = MaterialTheme.typography.labelLarge.copy(
                color = LocalLoopColors.current.coverInk, fontSize = 12.5.sp, lineHeight = 17.sp, letterSpacing = (-0.1).sp,
                fontWeight = if (index == 0 && facts.size > 1) FontWeight.ExtraBold else FontWeight(620),
                fontFeatureSettings = "tnum", textAlign = TextAlign.Center,
            ),
            maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
    }
    val place = Modifier.padding(top = FactsGap)
    when {
        metrics.stacked -> Column(place.padding(horizontal = WordsInset), horizontalAlignment = Alignment.CenterHorizontally) {
            facts.indices.forEach { text(it, Modifier) }
        }
        facts.size == 1 -> text(0, place.padding(horizontal = WordsInset))
        // As wide as the line above, or a little wider for a long "Under a minute left".
        else -> Row(place.widthIn(min = metrics.factsWidth).width(IntrinsicSize.Max), horizontalArrangement = Arrangement.SpaceBetween) {
            facts.indices.forEach { text(it, if (it == 0) Modifier else Modifier.padding(start = FactsGap)) }
        }
    }
}

/** Nothing in progress, and what to do about it. */
@Composable
internal fun BareWords(
    metrics: LibraryPilePlace,
    invitation: String,
    modifier: Modifier = Modifier,
    title: String = NothingInProgress,
) {
    Column(modifier.widthIn(max = WidestWords).fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        PileTitle(title, metrics)
        PileLine(invitation, Modifier.padding(horizontal = WordsInset), lines = 2)
    }
}

@Composable
internal fun QuietWords(metrics: LibraryPilePlace, modifier: Modifier = Modifier) {
    val quiet = Modifier.background(LocalLoopColors.current.coverInk.copy(alpha = QuietAlpha), CircleShape)
    Column(
        modifier, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        Spacer(Modifier.width(metrics.cover.width).height(QuietTitle).then(quiet))
        Spacer(Modifier.width(metrics.cover.width * NeighbourSize).height(QuietLine).then(quiet))
        Spacer(Modifier.width(metrics.factsWidth).height(ProgressHeight).then(quiet))
    }
}

internal const val NothingInProgress = "Nothing in progress"
internal const val OpenAnything = "Open anything below to start"
internal val WidestWords = 560.dp
private const val WordsLeave = 0.03f
private const val WordsGone = 0.34f
private const val WordsRise = 0.42f
private const val SweepStart = 0.08f
private const val SweepEnd = 0.55f
private const val LeastTitle = 20f
private const val SmallTracking = -0.02f
private const val SureToFit = 0.98f
private const val TitleLeading = 1.12f
private val TitleInset = 48.dp
internal val MoreInset = 24.dp
internal val MoreIcon = 20.dp
private val LineGap = 3.dp
private val ProgressHeight = 5.dp
private val FactsGap = 7.dp
private const val MostFactsScale = 1.3f
private val PartGap = 2.dp
private val ShortestPart = 7.dp
private const val TrackAlpha = 0.24f
private val QuietTitle = 22.dp
private val QuietLine = 14.dp
