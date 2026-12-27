package com.example.unifiedreader.ui.components

/**
 * Where the folders of a drawer lie while it scrolls. All lengths are in one unit (dp or px).
 *
 * Folders lie [pitch] apart. One that reaches the top stops there, [edge] below the one before it, and sinks back
 * while the next ones come over it. At most [Edges] covered folders stay in view: after that the oldest slips out
 * of sight under the top as a new one arrives, so the drawer looks the same with ten lists and with a thousand.
 */
class AppFolderDrawerMetrics(val pitch: Float, val edge: Float) {
    /**
     * How many folders of [count] have reached the top at [scrolled] (how far the first one's own place has gone
     * past the top): 2.5 is the third folder with the fourth halfway over it.
     */
    fun reached(scrolled: Float, count: Int): Float {
        if (scrolled <= 0f || count < 1) return 0f
        val growing = pitch - edge
        val whole = scrolled / growing
        val reached = if (whole <= Edges) whole else Edges + (scrolled - growing * Edges) / pitch
        return reached.coerceAtMost(count - 1f)
    }

    /** Where folder [index] lies, measured from the top. The last folder takes the whole pile along when it goes on. */
    fun top(index: Int, scrolled: Float, count: Int): Float {
        val own = index * pitch - scrolled
        val reached = reached(scrolled, count)
        if (index >= reached) return own
        val last = count - 1
        val leaving = if (reached >= last) (scrolled - scrolledTo(last)).coerceAtLeast(0f) else 0f
        return edge * (index - (reached - Edges).coerceAtLeast(0f)) - leaving
    }

    /** How many folders lie on folder [index], counting the one on its way. */
    fun depth(index: Int, scrolled: Float, count: Int): Float = (reached(scrolled, count) - index).coerceAtLeast(0f)

    /** The scroll at which folder [index] has just reached the top and nothing lies on it. */
    fun scrolledTo(index: Int): Float = index * pitch - edge * index.coerceAtMost(Edges)

    companion object {
        const val Edges = 4

        /** Deeper than this a folder is out of sight. */
        const val Hidden = 4.6f
        private const val Shrink = 0.034f
        private const val DimStep = 0.2f
        private const val DimMost = 0.62f

        fun scale(depth: Float): Float = 1f - Shrink * depth.coerceAtMost(Edges + 1f)

        fun dim(depth: Float): Float = (DimStep * depth).coerceIn(0f, DimMost)
    }
}
