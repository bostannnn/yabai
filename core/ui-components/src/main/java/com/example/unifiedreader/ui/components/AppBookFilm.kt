package com.example.unifiedreader.ui.components

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.GraphicsContext
import com.example.unifiedreader.ui.theme.ReaderPageColors

// The owner judges the motion on their tablet. False restores fade-through everywhere.
const val BookFilmEnabled = true

data class AppBookFilmBook(
    val id: String,
    val thin: Boolean,
    val rightToLeft: Boolean,
    val firstPage: Boolean,
    val tones: LoopCoverTones,
    val paper: ReaderPageColors,
)

@Stable
class AppBookFilm(
    val book: AppBookFilmBook,
    private val places: AppBookPlaces,
    private val graphics: GraphicsContext,
    private val kind: String,
    private val origin: Rect,
) {
    private val clock = BookFilmClock()
    val progress get() = clock.progress
    var isRunning by mutableStateOf(true)
        private set
    var isClosing by mutableStateOf(false)
        private set
    internal var landed by mutableStateOf(false)
        private set
    internal var opacity by mutableFloatStateOf(1f)
        private set
    internal var from by mutableStateOf(origin)
        private set
    internal var place by mutableStateOf<AppBookPlace?>(null)
        private set
    private var fading = false

    /** The cover as it was in its place can be shown, and the larger picture may fade in over it. */
    internal val hasPicture get() = place?.picture != null

    /** Kept for a whole run, so that a cover that began to turn goes on turning. */
    internal var isFirstPage by mutableStateOf(book.firstPage)
        private set
    internal var readerOnFirstPage = book.firstPage

    fun lift(source: AppBookPlace) {
        release()
        from = source.bounds() ?: origin
        place = source
        if (!source.isInOtherWindow) source.picture = graphics.createGraphicsLayer()
        source.isLifted = true
    }

    fun release() {
        place?.let {
            it.picture?.let(graphics::releaseGraphicsLayer)
            it.picture = null
            it.isLifted = false
        }
        place = null
    }

    fun pull(share: Float) {
        startClosing()
        isRunning = true
        isClosing = true
        findReturn()
        clock.pull(share)
    }

    suspend fun open() = play(closing = false)

    suspend fun close() = play(closing = true)

    private fun startClosing() {
        if (!isRunning) isFirstPage = readerOnFirstPage
    }

    private fun findReturn(): Boolean {
        if (place?.attached != true) {
            val target = places.placeToReturn(book.id, kind, origin.center)
            if (target != null) lift(target)
        }
        // The shelf may sort itself anew while the book is on its way: it was just read.
        place?.bounds()?.let { from = it }
        return place?.attached == true
    }

    private suspend fun play(closing: Boolean) {
        landed = false
        if (closing) startClosing()
        isClosing = closing
        isRunning = true
        var last = withFrameNanos { it }
        val start = last
        var done = false
        while (!done) {
            val now = withFrameNanos { it }
            val elapsed = (now - last) / NanosPerMillis
            last = now
            if (closing && !fading && !findReturn()) {
                fading = now - start >= ReturnTimeout
            } else if (fading) {
                val delta = elapsed.coerceAtMost(MaxStep) / FadeMillis
                opacity = (opacity + if (closing) -delta else delta).coerceIn(0f, 1f)
                done = closing && opacity == 0f
                if (!closing && opacity == 1f) fading = false
            } else {
                done = clock.step(elapsed, closing, if (isFirstPage && book.thin) NoTurnShare else 1f)
            }
        }
        release()
        landed = closing
        isClosing = false
        isRunning = false
    }
}

internal class BookFilmClock {
    var progress by mutableFloatStateOf(0f)
        private set
    private var rate = 0f
    private var grip = 1f

    fun pull(share: Float) {
        rate = 0f
        progress = grip * (1f - share.coerceIn(0f, 1f) * FingerShare)
    }

    fun step(millis: Float, closing: Boolean, share: Float = 1f): Boolean {
        val dt = millis.coerceIn(0f, MaxStep)
        val speed = (if (closing) -1f / CloseMillis else 1f / OpenMillis) / share
        // Start a full run at tempo. Only changes of direction need a soft turn.
        if (rate == 0f && (progress == 0f || progress == 1f)) rate = speed
        rate += (speed - rate) * (1f - kotlin.math.exp(-dt / TurnMillis))
        progress = (progress + rate * dt).coerceIn(0f, 1f)
        val done = if (closing) progress <= EndTolerance else progress >= 1f - EndTolerance
        if (done) {
            progress = if (closing) 0f else 1f
            rate = 0f
        }
        // If a gesture interrupts the lift, start under the finger instead of jumping to the end.
        grip = if (done) 1f else progress
        return done
    }
}

private const val OpenMillis = 900f
private const val CloseMillis = 600f
// Nothing turns, so there is less to see.
private const val NoTurnShare = 0.7f
private const val FadeMillis = 200f
private const val ReturnTimeout = 300_000_000L
private const val NanosPerMillis = 1_000_000f
private const val EndTolerance = 0.00001f
private const val MaxStep = 34f
private const val TurnMillis = 45f
private const val FingerShare = 0.72f
