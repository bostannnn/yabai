package com.example.unifiedreader.feature.library

import androidx.compose.runtime.Immutable
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.coerceAtLeast
import androidx.compose.ui.unit.coerceAtMost
import androidx.compose.ui.unit.coerceIn
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.lerp
import androidx.compose.ui.unit.min
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.pileRamp

/*
 * How large the library's header is, and where its front cover goes while the list comes up over it. Plain numbers:
 * tests and the iPhone can compare them. Every height counts from the lower edge of the status bar.
 */

/** What stands in the header: the books you are reading (or their places while they load), or one line without any. */
internal enum class LibraryFoldContent { Books, Pile, Line }

/** The room that the pile and its words have: the header of the list, or the pane beside it. */
internal interface LibraryPilePlace {
    val width: Dp

    /** The front cover; [DpSize.Zero] where only a line of words stands. */
    val cover: DpSize
    val coverTop: Dp
    val wordsTop: Dp

    /** Below this nothing belongs to the book in front any more. */
    val wordsEnd: Dp

    /** One line of the title, its size in sp, and how far below it the line with the progress lies. */
    val titleLine: Dp
    val titleSize: Float
    val progressGap: Dp
    val factsWidth: Dp

    /** Large text: how far you are, the page and the time left stand below each other. */
    val stacked: Boolean
    val compactWords: Boolean get() = false

    /** What is kept free for the line under the title, so that nothing below it moves from book to book; null: only what it needs. */
    val lineRoom: Dp? get() = null

    /** Where the pile's own centre lies: the front cover at rest. */
    val coverCenterY: Dp get() = coverTop + cover.height / 2

    /**
     * Which book lies [aside] of the middle (above 0 towards the end) and [down] below the status bar while nothing is
     * folded: 0 for the one in front and its words, 1 for the next one. Null where nothing lies.
     */
    fun booksAside(aside: Dp, down: Dp): Int? {
        val away = (if (aside < 0.dp) -aside else aside) / cover.width
        val books = when {
            down < coverTop || down > wordsEnd -> null
            down > coverTop + cover.height || away <= FrontHalf -> 0
            away <= NextEnd -> 1
            away <= SecondEnd -> 2
            else -> null
        }
        return if (aside < 0.dp) books?.unaryMinus() else books
    }
}

/** The header of one window. The list lies [height] below the status bar while it is open and [LibraryFoldBar] below it when it is up. */
@Immutable
internal data class LibraryFoldMetrics(
    override val width: Dp,
    val height: Dp,
    override val cover: DpSize,
    override val stacked: Boolean,
    /** Too low a window for both: it opens with the list up, and the books are a pull away. */
    val startsUp: Boolean,
    override val titleLine: Dp,
    override val compactWords: Boolean = false,
    val hasHint: Boolean = false,
) : LibraryPilePlace {
    override val coverTop: Dp get() = CoverTop
    override val wordsEnd: Dp get() = height
    override val titleSize: Float get() = TitleSize
    override val progressGap: Dp get() = if (hasHint) AppLayout.headingGap else ProgressGap
    override val factsWidth: Dp get() = FactsWidth

    /** How far the list travels. */
    val range: Dp get() = height - LibraryFoldBar

    /** Under the cover; without one, in the middle between the tools and the list. */
    override val wordsTop: Dp
        get() {
            val words = LineHeight * (titleLine / TitleLine)
            val gap = if (hasHint) LoopLayout.readingLabelGap else WordsGap
            return if (cover == DpSize.Zero) LibraryFoldBar + (range - words) / 2 else CoverTop + cover.height + gap
        }

    /** The front cover, [progress] of the way (0 open, 1 the bar): it gets small first and moves after that. */
    fun coverAt(progress: Float): LibraryFoldedCover {
        val rise = pileRamp(progress, RiseStart, 1f)
        val size = lerp(cover.width, SmallCover.width, pileRamp(progress, 0f, 1f))
        val tall = size * (cover.height / cover.width)
        return LibraryFoldedCover(
            centerX = lerp((width - cover.width) / 2, SmallCoverStart, rise) + size / 2,
            centerY = lerp(CoverTop, SmallCoverTop, rise) + tall / 2,
            scale = size / cover.width,
        )
    }

    internal companion object {
        /** The tools stand above the cover. */
        val CoverTop = 65.dp
        val WordsGap = 15.dp
    }
}

/** The front cover's centre, from the start edge and the status bar, and its size of the full one's. */
internal data class LibraryFoldedCover(val centerX: Dp, val centerY: Dp, val scale: Float)

/**
 * The header for a window of [width] by [height], [statusBar] included. It takes 57 % of the height, 420 to 540 high,
 * and no more than the cover and the words need: the rest is the list's. From a text size of 1.3 the cover makes
 * room for the words, and the header may be higher.
 */
internal fun libraryFoldMetrics(
    width: Dp,
    height: Dp,
    statusBar: Dp,
    fontScale: Float,
    content: LibraryFoldContent = LibraryFoldContent.Books,
): LibraryFoldMetrics {
    val startsUp = libraryStartsUp(height)
    val largeText = fontScale >= LargeFoldText
    val stacked = fontScale >= StackedText || FactsWidth * fontScale > width - WordsInset * 2
    val titleLine = TitleLine * fontScale.coerceAtLeast(1f)
    if (content == LibraryFoldContent.Line) {
        val lines = LineHeight * fontScale.coerceAtLeast(1f)
        return LibraryFoldMetrics(width, LineHeaderInset + lines, DpSize.Zero, stacked, startsUp, titleLine)
    }
    val available = height - statusBar - LibraryFoldMetrics.CoverTop
    val hasHint = content == LibraryFoldContent.Pile
    val hint = if (hasHint) hintExtraHeight(fontScale) else 0.dp
    val phonePile = hasHint && min(width, height) < WideWindow
    val fullWords = wordsHeight(fontScale, stacked, phonePile) + hint
    val compact = available < LeastCover + fullWords
    val limit = available - SmallCover.height
    val stackFacts = when {
        !compact -> stacked
        FactsWidth * fontScale <= min(width - WordsInset * 2, WidestWords) -> false
        // In a short split window use the existing single row if three rows would crowd out the hint.
        else -> !phonePile || wordsHeight(fontScale, stacked = true, phonePile = true, compact = true) + hint <= limit
    }
    val needed = if (compact) wordsHeight(fontScale, stackFacts, phonePile, compact = true) + hint else fullWords
    val words = needed.coerceAtMost(limit)
    val share = height * if (largeText) LargeShare else HeaderShare
    val most = share.coerceIn(LeastHeader, if (largeText) MostLargeHeader else MostHeader)
    // The list has to look in from below, or nobody finds it.
    val room = min(most, height - ListPeek) - statusBar - LibraryFoldMetrics.CoverTop - words
    val widest = if (width >= WideWindow) WideCover else min(width * CoverShare, MostCover)
    val minimum = min(LeastCover, available - words).coerceAtLeast(SmallCover.height)
    val coverHeight = room.coerceAtMost(widest * LibraryFoldCoverRatio).coerceAtLeast(minimum)
    val cover = DpSize(coverHeight / LibraryFoldCoverRatio, coverHeight)
    return LibraryFoldMetrics(
        width, LibraryFoldMetrics.CoverTop + coverHeight + words, cover, stackFacts, startsUp, titleLine, compact, hasHint,
    )
}

/** Whether the library's list slides up over the books you are reading; on a tablet's side they lie beside each other. */
fun libraryListSlidesUp(width: Dp, height: Dp, fontScale: Float): Boolean =
    libraryStartsUp(height) || readingPaneWidth(width, height, fontScale) == null

/** Whether a window so high is too low for both: it opens with the list up. */
internal fun libraryStartsUp(height: Dp): Boolean = height < LowWindow

/** The two lines below the facts share the space saved by closing the gaps above the title and the progress line. */
private fun hintExtraHeight(fontScale: Float): Dp {
    val height = AppLayout.headingGap + AppLayout.gridGap * 2 * fontScale.coerceAtLeast(1f)
    return height + (LoopLayout.readingLabelGap - LibraryFoldMetrics.WordsGap) + (AppLayout.headingGap - ProgressGap)
}

/** From the cover's foot to the list: the title, a line, the bar, and where you are in the book. */
private fun wordsHeight(fontScale: Float, stacked: Boolean, phonePile: Boolean, compact: Boolean = false): Dp {
    val text = fontScale.coerceAtLeast(1f)
    val title = when {
        // A compact title stays on one line but can still use the full-size font's ascent and descent.
        compact -> if (phonePile) TitleLine + AppLayout.headingGap else TitleLine
        // PileTitle can wrap even at normal size. Keep the same room as the front book changes.
        phonePile || fontScale >= LargeFoldText -> TitleLine * TwoTitleLines
        else -> TitleLine
    }
    val byline = if (compact) 0.dp else ByLine
    val facts = if (stacked) StackedFacts else 1
    val spaces = if (compact) CompactWordsSpaces else WordsSpaces
    return LibraryFoldMetrics.WordsGap + (title + byline + FactLine * facts) * text + spaces
}

/** Where a scroll that ends between the two goes on to: the way it was thrown, or up once it is [Turn] of the way. */
internal fun libraryFoldGoal(scrolled: Int, range: Int, velocity: Float, flick: Float): Int = when {
    velocity > flick -> range
    velocity < -flick -> 0
    else -> if (scrolled > range * Turn) range else 0
}

/** Whether something [scrolled] far and on its way to [target] would stop between open and up. */
internal fun libraryFoldEndsBetween(scrolled: Int, target: Float, range: Int): Boolean =
    scrolled in 1 until range && target > 0f && target < range

/**
 * Whether the list has no way back: the header is open or, while the list is [held] up, its own first row, the one
 * after the header, is at the bar.
 */
internal fun libraryFoldAtTop(row: Int, offset: Int, held: Boolean): Boolean =
    if (held) row == 0 || row == 1 && offset == 0 else row == 0 && offset == 0

/** The bar that the header folds into, below the status bar. */
internal val LibraryFoldBar = 59.dp
internal const val LibraryFoldCoverRatio = 1.5f
internal val SmallCover = DpSize(34.dp, 51.dp)
internal val SmallCoverStart = 20.dp
private val SmallCoverTop = 2.dp

/** From this height down, a window shows the list or the books, not both. */
private val LowWindow = 480.dp
internal val WideWindow = 600.dp
internal val WordsInset = 24.dp
internal val FactsWidth = 250.dp

private val LeastHeader = 420.dp
private val MostHeader = 540.dp
private val MostLargeHeader = 640.dp
private const val HeaderShare = 0.57f
private const val LargeShare = 0.68f
private val ListPeek = 40.dp

private const val CoverShare = 0.4103f
private val MostCover = 180.dp
private val WideCover = 200.dp
private val LeastCover = 96.dp

internal const val LargeFoldText = 1.3f
private const val StackedText = 1.6f
private const val StackedFacts = 3

/** A long title gets smaller before it breaks: its two lines are no higher than this many of a short one's. */
private const val TwoTitleLines = 1.5f
private val TitleLine = 31.dp
private const val TitleSize = 27f
private val ProgressGap = 12.dp
private val ByLine = 20.dp
private val FactLine = 17.dp
private val WordsSpaces = 45.dp
private val CompactWordsSpaces = 32.dp
private val LineHeaderInset = 139.dp
private val LineHeight = 54.dp

// The pile's own places (AppCoverPilePose): where the front cover ends, the next one, and the one after it.
private const val FrontHalf = 0.5f
private const val NextEnd = 1f
private const val SecondEnd = 1.16f

private const val RiseStart = 0.1f
private const val Turn = 0.42f
