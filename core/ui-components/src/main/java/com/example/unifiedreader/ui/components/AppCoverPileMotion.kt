package com.example.unifiedreader.ui.components

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.MotionDurationScale
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch

/** What moves a pile: a finger holds it, or it travels by itself. One of the two at a time, and the last one wins. */
internal class PileMotion(private val scope: CoroutineScope, at: Float) {
    private var travel: Job? = null

    var position by mutableFloatStateOf(at)
        private set

    /** 0: the covers lie on each other. 1: they stand clear. */
    var spread by mutableFloatStateOf(0f)
        private set

    var isMoving by mutableStateOf(false)
        private set

    /** Counts the books that a swipe brings to the front, under the finger and after it. */
    var ticks by mutableIntStateOf(0)
        private set
    private var swiped = false

    /** False when animations are switched off in Android's settings. */
    val travels: Boolean get() = durationScale > 0f

    private val durationScale: Float get() = scope.coroutineContext[MotionDurationScale]?.scaleFactor ?: 1f

    /** A finger takes the pile where it is and as open as it is. */
    fun hold() {
        travel?.cancel()
        swiped = true
        isMoving = true
    }

    fun move(position: Float, spread: Float) {
        if (swiped && position.roundToInt() != this.position.roundToInt()) ticks++
        this.position = position
        this.spread = spread
    }

    /** Lets the pile run to book [to], from [speed] books a second, and calls [arrived] there. */
    fun run(to: Int, speed: Float, bySwipe: Boolean, arrived: () -> Unit) {
        travel?.cancel()
        swiped = bySwipe
        isMoving = true
        val isThere = position == to.toFloat() && spread == 0f && speed == 0f
        if (travels && !isThere) {
            travel = scope.launch {
                travel(to, speed)
                arrived()
            }
        } else {
            move(to.toFloat(), spread = 0f)
            arrived()
        }
    }

    /** Puts the pile down at [book] at once. */
    fun rest(book: Int) {
        travel?.cancel()
        swiped = false
        position = book.toFloat()
        spread = 0f
        isMoving = false
    }

    private suspend fun travel(to: Int, speed: Float) {
        val spring = PileSpring(position, to.toFloat(), speed)
        val open = PileSpread(spread)
        var begun = Long.MIN_VALUE
        var last = 0f
        do {
            val onTheWay = withFrameNanos { now ->
                if (begun == Long.MIN_VALUE) begun = now
                // Android's setting for slower or faster animations. Switched off on the way, the pile is there.
                val scale = durationScale
                if (scale <= 0f) return@withFrameNanos false
                val elapsed = (now - begun) / Second / scale
                val at = spring.position(elapsed)
                // Open until the last book is the front one, then the pile lies back together.
                open.follow(if (abs(at - to) > HalfABook) 1f else 0f, elapsed - last)
                last = elapsed
                move(at, open.value)
                abs(at - to) > Near || abs(spring.speed(elapsed)) > Slow || open.value > Near
            }
        } while (onTheWay)
        move(to.toFloat(), spread = 0f)
    }
}

/**
 * The way to the landing point, in books, from the finger's [speed] towards it. Longer ways are softer, and none
 * swings past a book: a critically damped spring of mass 1, whose stiffness is [rate] squared.
 */
internal class PileSpring(from: Float, private val to: Float, speed: Float) {
    private val away = from - to
    private val distance = max(ShortestWay, abs(away))

    /** At twice the speed over the way the pile neither jerks forward nor brakes when the finger lets go. */
    val rate = (2 * abs(speed) / distance).coerceIn(ShortRate - SofterRate * (distance - 1f).coerceIn(0f, 1f), FastestRate)

    private val start = (rate * distance + SpareSpeed).let { speed.coerceIn(-it, it) }
    private val drift = start + rate * away

    fun position(seconds: Float): Float = to + (away + drift * seconds) * exp(-rate * seconds)

    fun speed(seconds: Float): Float = (start - rate * drift * seconds) * exp(-rate * seconds)
}

/** How open the pile is while it travels by itself: one exact step of a spring that never swings, at any frame rate. */
internal class PileSpread(value: Float = 0f) {
    var value = value
        private set
    private var speed = 0f

    fun follow(target: Float, seconds: Float) {
        val rate = if (target > value) OpenRate else CloseRate
        val away = value - target
        val drift = speed + rate * away
        val left = exp(-rate * seconds)
        value = max(0f, target + (away + drift * seconds) * left)
        speed = (speed - rate * drift * seconds) * left
    }
}

private const val Second = 1e9f
private const val HalfABook = 0.5f

// Closer than half a pixel nobody sees the end of a long way.
private const val Near = 0.002f
private const val Slow = 0.02f

private const val ShortestWay = 0.01f
private const val ShortRate = 15f
private const val SofterRate = 7f
private const val FastestRate = 22f
private const val SpareSpeed = 8f
private const val OpenRate = 20f
private const val CloseRate = 16f
