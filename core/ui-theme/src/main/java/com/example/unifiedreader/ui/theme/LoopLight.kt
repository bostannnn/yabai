package com.example.unifiedreader.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.ui.graphics.Color
import kotlin.math.sqrt

/**
 * The light of one of the journal's panels: a dark [ground] turning into [fade], lit by [shine], with
 * [accent] for its figures. The lights are the same in every theme, like covers are, so a panel is known
 * by its colour and its text is checked once. High-contrast themes don't use them.
 */
@Immutable
data class LoopLight(val fade: Color, val shine: Color, val accent: Color, val ground: Color = Night) {
    companion object {
        private val Night = Color(0xFF171822)

        /** The hours' bars, bottom to top, and the peak. */
        val hourBase = Color(0xFF008DFF)
        val hourTop = Color(0xFF49F9FF)
        val peak = Color(0xFFFFCC19)

        val time = LoopLight(fade = Color(0xFF131555), shine = Color(0xFF8A3DFF), accent = Color.White)
        val timeByMonth = time.copy(accent = hourTop)
        // Kept lower than the other lights, so the calendar's own squares are what shines.
        val days = LoopLight(fade = Color(0xFF12333F), shine = Color(0xFF077C80), accent = Color(0xFF72F9E1))
        val pages = LoopLight(fade = Color(0xFF421533), shine = Color(0xFFF84985), accent = Color(0xFFFF9BD0))
        val ratings = LoopLight(
            fade = Color(0xFF481001), shine = Color(0xFFFD430A), accent = Color(0xFFFFE100), ground = Color(0xFF281014),
        )
        val finished = LoopLight(fade = Color(0xFF602227), shine = Color(0xFFEB6B32), accent = Color(0xFFFFD5A7))
        val books = LoopLight(fade = Color(0xFF142653), shine = Color(0xFF415CF6), accent = Color(0xFFADCAFF))
        val mostRead = LoopLight(fade = Color(0xFF0D4540), shine = Color(0xFF1CA372), accent = Color(0xFF72F9E1))

        val all = listOf(time, timeByMonth, days, pages, ratings, finished, books, mostRead)

        /** How much of [shine] the brightest spot of a panel holds. */
        const val ShineAlpha = 0.42f

        /** Text on a light, and the quieter text beside it. */
        val ink = Color.White
        val quietInk = Color.White.copy(alpha = 0.82f)

        /** A rating's bars; the most common one takes the ratings' accent. */
        val ratingBar = Color(0xFFFF6A1F)

        /** The day something was finished. */
        val finishedDay = Color(0xFFFFCB95)
        val onFinishedDay = Color(0xFF3A2322)

        /** The lines under the books you read, one after another. */
        val bookLines = listOf(
            Color(0xFF72F9E1), Color(0xFFFFC785), Color(0xFFFF9BD0), Color(0xFF9DB6FF), Color(0xFFD89EFC),
        )

        /**
         * A calendar day's square and its text for [share] of the busiest day's reading, 0 to 1. The shortest
         * day is already lighter than the panel: a day with some reading never looks emptier than one without.
         */
        fun day(share: Float): Pair<Color, Color> {
            val part = share.coerceIn(0f, 1f)
            return if (part <= DenseDay) {
                mix(ShortestDay, HalfDay, part / DenseDay) to ink
            } else {
                mix(LongDay, days.accent, (part - DenseDay) / (1f - DenseDay)) to OnLongDay
            }
        }

        /** The same day as a dot in the year, where there is no text to keep readable. */
        fun dot(share: Float): Color = mix(ShortestDot, days.accent, sqrt(share.coerceIn(0f, 1f)))

        // White reads on the squares up to half of the busiest day, dark ink on the longer ones.
        private const val DenseDay = 0.5f
        private val ShortestDay = Color(0xFF1C6A6C)
        private val HalfDay = Color(0xFF1E8081)
        private val LongDay = Color(0xFF43B9AC)
        private val OnLongDay = Color(0xFF04262B)
        private val ShortestDot = Color(0xFF23817F)

        // Mixed channel by channel, as the design's CSS does.
        private fun mix(from: Color, to: Color, part: Float) = Color(
            red = from.red + (to.red - from.red) * part,
            green = from.green + (to.green - from.green) * part,
            blue = from.blue + (to.blue - from.blue) * part,
        )
    }
}
