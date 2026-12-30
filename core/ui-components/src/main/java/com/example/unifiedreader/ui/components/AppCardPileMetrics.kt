package com.example.unifiedreader.ui.components

/** Drawing relative to a card's natural position. A covered card leaves only a decorative edge. */
internal data class AppCardPose(
    val shift: Float = 0f,
    val depth: Float = 0f,
    val covered: Boolean = false,
) {
    val scale: Float get() = AppFolderDrawerMetrics.scale(depth)
    val dim: Float get() = AppFolderDrawerMetrics.dim(depth)
    val hidden: Boolean get() = depth > AppFolderDrawerMetrics.Hidden
}

/** The card leading a column, the share of the way to the next card's stop, and the distance past the last stop. */
internal data class AppCardLead(val row: Int, val share: Float, val beyond: Float, val entering: Float? = null)

/** With more cards than columns every column piles; a lone card on the short side waits at the top for the other. */
internal fun appCardPileStacks(columns: Int, count: Int, motion: Boolean): Boolean = motion && count > columns

/** The distance at which every column has its last card in front: the page ends there. */
internal fun appCardPileEnd(piles: List<AppCardPileMetrics>): Float = piles.maxOfOrNull { it.lastStop } ?: 0f

/** Read across, then measure down each column independently. */
internal fun appCardPileColumns(
    heights: List<Int>,
    columns: Int,
    spacing: Int,
    viewport: Int,
    edge: Float,
): List<AppCardPileMetrics> = List(columns) { column ->
    val own = (column until heights.size step columns).map { heights[it] }
    AppCardPileMetrics(own, spacing, viewport, edge)
}

/** One column in pixels. Only its measured heights, never a scroll tick, change the stops. */
internal data class AppCardPileMetrics(
    private val heights: List<Int>,
    private val spacing: Int,
    private val viewport: Int,
    private val edge: Float,
) {
    private val tops = IntArray(heights.size)
    private val stops = FloatArray(heights.size)
    private val passes = FloatArray(heights.size)
    private val hangs = IntArray(heights.size)
    val height: Int

    init {
        var y = 0
        var tallest = 0
        heights.forEachIndexed { index, h ->
            val lip = edge * minOf(index, AppFolderDrawerMetrics.Edges)
            tops[index] = y
            // Let the bottom of an oversized card enter the viewport before pinning it.
            passes[index] = (lip + h - maxOf(viewport.toFloat(), edge)).coerceAtLeast(0f)
            stops[index] = y - lip + passes[index]
            hangs[index] = (tallest - h).coerceAtLeast(0)
            tallest = maxOf(tallest, h)
            y += h + spacing
        }
        height = (y - spacing).coerceAtLeast(0)
    }

    /** Where the last card comes to the front. */
    val lastStop: Float get() = stops.lastOrNull() ?: 0f

    /** A standalone list needs no extra travel when all the cards and its bottom padding already fit. */
    fun independentHeight(after: Int): Int {
        val available = viewport - after
        return if (height <= available) height else maxOf(height, available + kotlin.math.ceil(lastStop).toInt())
    }

    fun top(index: Int): Int = tops[index]

    /** How much ground to draw below a short card so an older, longer one cannot show through. */
    fun hang(index: Int): Int = hangs.getOrElse(index) { 0 }

    private fun reached(scrolled: Float): Float {
        var front = 0
        while (front < stops.lastIndex && scrolled >= stops[front + 1]) front++
        if (front == stops.lastIndex || scrolled <= stops[front]) return front.toFloat()
        return front + (scrolled - stops[front]) / (stops[front + 1] - stops[front])
    }

    /** [end] is where the whole pile starts to leave; a shorter column holds its last card in front until then. */
    fun pose(index: Int, scrolled: Float, end: Float = lastStop): AppCardPose = when {
        // Asked about a card it has not measured yet (the cards changed, the layout follows): it rests.
        index > stops.lastIndex -> Rest
        index == stops.lastIndex -> (minOf(scrolled, end) - stops.last()).let { held -> if (held > 0f) AppCardPose(shift = held) else Rest }
        else -> covered(index, scrolled, (scrolled - end).coerceAtLeast(0f))
    }

    private fun covered(index: Int, scrolled: Float, leaving: Float): AppCardPose {
        val front = reached(scrolled)
        if (index >= front) return Rest
        val displaced = (front - AppFolderDrawerMetrics.Edges).coerceAtLeast(0f)
        val pinned = edge * (index - displaced) - passes[index] - leaving
        val depth = front - index
        // A very tall successor can eclipse this card before reaching its own stop.
        val covered = depth >= 1f || tops[index + 1] - scrolled <= pinned
        return AppCardPose(pinned - (tops[index] - scrolled), depth, covered)
    }

    /** Where the page stands in cards, not pixels; null while the first card has not reached its stop. */
    fun lead(scrolled: Float): AppCardLead? {
        if (stops.isEmpty() || scrolled <= stops.first()) return null
        val front = reached(scrolled)
        val row = front.toInt()
        return AppCardLead(row, front - row, (scrolled - stops.last()).coerceAtLeast(0f))
    }

    /** Include the first card at rest, and the exposed part of a tall card before its pinning stop. */
    fun independentLead(scrolled: Float): AppCardLead? {
        if (stops.isEmpty()) return null
        val row = stops.indices.lastOrNull { scrolled >= stops[it] - passes[it] } ?: 0
        val start = stops[row] - passes[row]
        return if (scrolled <= stops[row]) {
            AppCardLead(row, 0f, 0f, (scrolled - start).coerceAtLeast(0f))
        } else {
            lead(scrolled)
        }
    }

    /** The distance that puts [lead] back in front after the cards were measured anew. */
    fun scrolledTo(lead: AppCardLead): Float {
        if (stops.isEmpty()) return 0f
        val row = lead.row.coerceIn(0, stops.lastIndex)
        return when {
            lead.entering != null -> stops[row] - passes[row] + lead.entering.coerceAtMost(passes[row])
            row == stops.lastIndex -> stops[row] + lead.beyond
            else -> stops[row] + lead.share * (stops[row + 1] - stops[row])
        }
    }

    private companion object {
        val Rest = AppCardPose()
    }
}
