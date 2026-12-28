package com.example.unifiedreader.feature.journal

import android.animation.ValueAnimator
import android.os.SystemClock
import androidx.compose.animation.core.withInfiniteAnimationFrameMillis
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.layout.onVisibilityChanged
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.compose.LocalLifecycleOwner
import androidx.lifecycle.repeatOnLifecycle
import com.example.unifiedreader.ui.components.LocalAppCardCovered
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.collectLatest

private const val VisibleFraction = 0.05f
// Soft glows drift at most about 60 px/s, so roughly 8 fps is enough.
internal const val JournalLightTickMillis = 120L
// The beam's thin lines travel up to 110 px/s and need roughly 16 fps.
internal const val JournalBeamTickMillis = 60L
// The bars share the beam's ticks. 40 ms did not nest in 60: together they drew up to 33 frames a second.
internal const val JournalBarTickMillis = 60L
internal const val JournalStill = -1L

/** Only draw and layer callbacks read [millis]. The chart counts from entry, the lights share wall time. */
internal class JournalMotion(
    private val hourly: Boolean,
    private val lifecycle: Lifecycle,
    private val scale: MotionDurationScale?,
) {
    val enabled: Boolean
        get() = scale?.scaleFactor != 0f && ValueAnimator.areAnimatorsEnabled()
    private val risesNow: Boolean
        get() = hourly && enabled && lifecycle.currentState == Lifecycle.State.RESUMED
    var enteredAt by mutableLongStateOf(JournalStill)
        private set
    var millis by mutableLongStateOf(JournalStill)
        private set
    val visibility = Modifier.onVisibilityChanged(minFractionVisible = VisibleFraction) { visible ->
        enteredAt = if (visible) SystemClock.elapsedRealtime() else JournalStill
        // Start at the foot of the bar even if the first draw precedes the collector.
        if (visible && risesNow) millis = 0L
    }

    suspend fun play(start: Long, values: List<Long>?, highlighted: List<Boolean>, lightTick: Long) {
        try {
            millis = sample(start)
            while (true) {
                val now = SystemClock.uptimeMillis()
                val wait = if (values == null) {
                    journalFrameDelay(now, lightTick)
                } else {
                    journalChartFrameDelay(now, millis, values, highlighted)
                }
                if (wait == JournalStill) break
                delay(wait)
                withInfiniteAnimationFrameMillis { millis = sample(start) }
            }
        } finally {
            millis = JournalStill
        }
    }

    private fun sample(start: Long): Long =
        if (hourly) SystemClock.elapsedRealtime() - start else System.currentTimeMillis()
}

// A pinned card still intersects the viewport even when the next card hides all of its content.
internal fun journalMotionEntry(enteredAt: Long, enabled: Boolean, covered: Boolean): Long =
    if (enabled && !covered) enteredAt else JournalStill

// All panels aim for the next multiple of their period on the same uptime clock.
internal fun journalFrameDelay(uptime: Long, period: Long): Long = period - uptime % period

@Composable
internal fun rememberJournalMotion(
    values: List<Long>? = null,
    highlighted: List<Boolean> = emptyList(),
    lightTick: Long = JournalLightTickMillis,
): JournalMotion {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val scale = rememberCoroutineScope().coroutineContext[MotionDurationScale]
    val hourly = values != null
    val motion = remember(lifecycle, scale, hourly) { JournalMotion(hourly, lifecycle, scale) }
    val covered by rememberUpdatedState(LocalAppCardCovered.current)
    // A selection changes which bars shimmer, but only a new entry or new totals restart the rise.
    val changedAt = remember(motion, values) { SystemClock.elapsedRealtime() }
    LaunchedEffect(motion, values, highlighted, lightTick) {
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            snapshotFlow { journalMotionEntry(motion.enteredAt, motion.enabled, covered) }.collectLatest { entered ->
                if (entered != JournalStill) motion.play(maxOf(changedAt, entered), values, highlighted, lightTick)
            }
        }
    }
    return motion
}
