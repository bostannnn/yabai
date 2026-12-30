package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.lerp
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.pileRamp

/*
 * How large the books beside the list are, and where the front cover goes while the list slides over them. Plain
 * numbers, as in LibraryFoldMetrics.kt. Every height counts from the lower edge of the status bar.
 */

/** The pane of one window: [width] wide while it is open, [LibraryStrip] while the list lies over it. */
@Immutable
internal data class LibraryPaneMetrics(
    override val width: Dp,
    override val cover: DpSize,
    override val coverTop: Dp,
    override val wordsTop: Dp,
    override val wordsEnd: Dp,
    override val titleLine: Dp,
) : LibraryPilePlace {
    override val titleSize: Float get() = PaneTitleSize
    override val progressGap: Dp get() = PaneProgressGap
    override val factsWidth: Dp get() = PaneFacts
    override val stacked: Boolean get() = false
    override val lineRoom: Dp get() = ByLine * (titleLine / TitleLine)

    /** The front cover, [progress] of the way (0 open, 1 in the strip): it gets small first and moves after that. */
    fun coverAt(progress: Float): LibraryFoldedCover {
        val rise = pileRamp(progress, RiseStart, 1f)
        val size = lerp(cover.width, StripCover.width, pileRamp(progress, 0f, 1f))
        val tall = size * (cover.height / cover.width)
        return LibraryFoldedCover(
            centerX = lerp(width, LibraryStrip, rise) / 2,
            centerY = lerp(coverTop, StripCoverTop, rise) + tall / 2,
            scale = size / cover.width,
        )
    }
}

/**
 * The pane of [width] in a library [height] high. The cover gets what the tools above it and the words below it leave,
 * 58 % of the width at most, and all of it stands a little above the middle.
 */
internal fun libraryPaneMetrics(width: Dp, height: Dp, fontScale: Float, content: LibraryFoldContent): LibraryPaneMetrics {
    val text = fontScale.coerceAtLeast(1f)
    val titleLine = TitleLine * text
    if (content == LibraryFoldContent.Line) {
        return LibraryPaneMetrics(width, DpSize.Zero, coverTop = 0.dp, wordsTop = height * LineShare, wordsEnd = height, titleLine)
    }
    val words = WordsGap + (TitleLine + ByLine + FactLine + ContinueLine) * text + WordsSpaces
    val tools = if (content == LibraryFoldContent.Pile) PaneTools + AppLayout.gridGap * 2 * text else PaneTools
    val tall = (height - tools - words - PaneFoot).coerceIn(LeastCover, width * CoverShare * LibraryFoldCoverRatio)
    val top = ((height - tall - words) * AboveShare).coerceAtLeast(tools)
    val cover = DpSize(tall / LibraryFoldCoverRatio, tall)
    return LibraryPaneMetrics(width, cover, top, wordsTop = top + tall + WordsGap, wordsEnd = top + tall + words, titleLine)
}

/** What is left of the pane while the list lies over it: the books as one column of small covers. */
internal val LibraryStrip = 108.dp
internal val StripCover = DpSize(64.dp, 96.dp)

/** Where the front cover lies in the column, below the sheet's top. */
internal val StripCoverTop = 18.dp

private const val PaneTitleSize = 31f
private val PaneProgressGap = 18.dp
private val PaneFacts = 280.dp
private const val CoverShare = 0.5784f
private val LeastCover = 96.dp

/** The number of books in progress stands above the cover. */
private val PaneTools = 78.dp
private val PaneFoot = 24.dp
private const val AboveShare = 0.385f
private const val LineShare = 0.3f

private val WordsGap = 24.dp
/** Two lines of a long title, which is 20 high then; a short one has one of 31 in the middle of it. */
private val TitleLine = 46.dp
private val ByLine = 23.dp
private val FactLine = 17.dp
private val ContinueLine = 20.dp
private val WordsSpaces = 86.dp
private const val RiseStart = 0.1f
