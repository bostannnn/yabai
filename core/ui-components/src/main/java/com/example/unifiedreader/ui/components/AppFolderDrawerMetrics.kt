package com.example.unifiedreader.ui.components

/**
 * Where the folders of a drawer lie while it scrolls. All lengths are in one unit (dp or px).
 * [pass] lets an oversized folder scroll past the top until its bottom is in view.
 *
 * Folders lie [pitch] apart. One that reaches the top stops there, [edge] below the one before it, and sinks back
 * while the next ones come over it. At most [Edges] covered folders stay in view: after that the oldest slips out
 * of sight under the top as a new one arrives, so the drawer looks the same with ten lists and with a thousand.
 */
class AppFolderDrawerMetrics(val pitch: Float, val edge: Float, private val pass: Float = 0f) {
    /**
     * How many folders of [count] have reached the top at [scrolled] (how far the first one's own place has gone
     * past the top): 2.5 is the third folder with the fourth halfway over it.
     */
    fun reached(scrolled: Float, count: Int): Float {
        if (scrolled <= pass || count < 1) return 0f
        val growing = pitch - edge
        val whole = (scrolled - pass) / growing
        val reached = if (whole <= Edges) whole else Edges + (scrolled - pass - growing * Edges) / pitch
        return reached.coerceAtMost(count - 1f)
    }

    /** Where folder [index] lies, measured from the top. The last folder takes the whole pile along when it goes on. */
    fun top(index: Int, scrolled: Float, count: Int): Float {
        val own = index * pitch - scrolled
        val reached = reached(scrolled, count)
        if (index >= reached) return own
        val last = count - 1
        val leaving = if (reached >= last) (scrolled - scrolledTo(last)).coerceAtLeast(0f) else 0f
        return edge * (index - (reached - Edges).coerceAtLeast(0f)) - pass - leaving
    }

    /** How many folders lie on folder [index], counting the one on its way. */
    fun depth(index: Int, scrolled: Float, count: Int): Float = (reached(scrolled, count) - index).coerceAtLeast(0f)

    /** The scroll at which folder [index] has just reached the top and nothing lies on it. */
    fun scrolledTo(index: Int): Float = pass + index * pitch - edge * index.coerceAtMost(Edges)

    /** Natural content includes the headings and footer, excluding both insets. Only a long column needs travel. */
    fun bottomPadding(viewport: Int, under: Int, content: Int, folderAndFooter: Int, count: Int): Int {
        if (count < 1 || content <= viewport - under) return under
        val edges = edge * minOf(count - 1, Edges)
        return maxOf(under, kotlin.math.ceil(viewport - folderAndFooter - edges + pass).toInt())
    }

    companion object {
        const val Edges = 4

        /** The next full-height slot must stay below the unobstructed bottom until this folder clears it. */
        fun tablet(pitch: Int, edge: Float, height: Int, viewport: Int, under: Int): AppFolderDrawerMetrics {
            val usable = (viewport - under).coerceAtLeast(0)
            val pass = (height + edge * Edges - usable).coerceAtLeast(0f)
            return AppFolderDrawerMetrics(if (pass > 0f) height.toFloat() else pitch.toFloat(), edge, pass)
        }

        /** Deeper than this a folder is out of sight. */
        const val Hidden = 4.6f
        private const val Shrink = 0.034f
        private const val DimStep = 0.2f
        private const val DimMost = 0.62f

        fun scale(depth: Float): Float = 1f - Shrink * depth.coerceAtMost(Edges + 1f)

        fun dim(depth: Float): Float = (DimStep * depth).coerceIn(0f, DimMost)
    }
}
