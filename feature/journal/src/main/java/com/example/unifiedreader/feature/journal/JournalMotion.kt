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
private const val FramesPerSecond = 24L
private const val SecondMillis = 1_000L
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

    suspend fun play(start: Long, values: List<Long>?) {
        val onlyHour = journalOnlyReadingHour(values)
        try {
            if (hourly) millis = SystemClock.elapsedRealtime() - start
            while (journalNeedsFrame(millis, onlyHour)) {
                val elapsed = withInfiniteAnimationFrameMillis { SystemClock.elapsedRealtime() - start }
                millis = if (hourly) elapsed else System.currentTimeMillis()
                delay(journalFrameDelay(elapsed))
            }
        } finally {
            millis = JournalStill
        }
    }
}

// A pinned card still intersects the viewport even when the next card hides all of its content.
internal fun journalMotionEntry(enteredAt: Long, enabled: Boolean, covered: Boolean): Long =
    if (enabled && !covered) enteredAt else JournalStill

// The chart selects the peak by default. Panel lights have no hourly values.
internal fun journalOnlyReadingHour(values: List<Long>?): Int? =
    values?.let { hours -> hours.indices.singleOrNull { hours[it] > 0L } }

internal fun journalNeedsFrame(elapsed: Long, onlyHour: Int?): Boolean =
    onlyHour == null || journalBarRise(elapsed, onlyHour) < 1f

// Aim for the next tick on the original timeline, even after a late display frame.
internal fun journalFrameDelay(elapsed: Long): Long {
    val next = elapsed * FramesPerSecond / SecondMillis + 1
    return (next * SecondMillis + FramesPerSecond - 1) / FramesPerSecond - elapsed
}

@Composable
internal fun rememberJournalMotion(values: List<Long>? = null): JournalMotion {
    val lifecycle = LocalLifecycleOwner.current.lifecycle
    val scale = rememberCoroutineScope().coroutineContext[MotionDurationScale]
    val hourly = values != null
    val motion = remember(lifecycle, scale, hourly) { JournalMotion(hourly, lifecycle, scale) }
    val covered by rememberUpdatedState(LocalAppCardCovered.current)
    LaunchedEffect(motion, values) {
        // Resuming alone doesn't restart the rise. Only a new entry or new totals do.
        val changedAt = SystemClock.elapsedRealtime()
        lifecycle.repeatOnLifecycle(Lifecycle.State.RESUMED) {
            snapshotFlow { journalMotionEntry(motion.enteredAt, motion.enabled, covered) }.collectLatest { entered ->
                if (entered != JournalStill) motion.play(maxOf(changedAt, entered), values)
            }
        }
    }
    return motion
}
