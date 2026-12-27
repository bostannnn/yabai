package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.SheetState
import androidx.compose.material3.SheetValue
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.MotionDurationScale
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Paint
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.math.sqrt
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Material's sheet as a fraction of its way up, read from the [place] it already animates and drags: null before it has one. */
@Stable
internal class BottomRise(private val place: () -> Float?) {
    var window = 0
    var height = 0

    /** Material keeps its sheet above the keyboard, so a sheet that is down has only come to the keyboard's top edge. */
    var keyboard: () -> Int = { 0 }

    /** A sheet that first stops at half the window is at rest there. */
    var halfway = false

    private val room: Int get() = window - keyboard()

    /** How far Material has slid the surface down inside its frame, which stays at the top of the window. */
    val offset: Float get() = place() ?: room.toFloat()

    val progress: Float get() = sheetRise(room, height, halfway, offset)

    /** Down to its last few pixels: nobody sees them go, and waiting for them keeps the page behind from answering. */
    val gone: Boolean get() = room - offset <= GonePx

    /** The middle of what shows, in the frame Material slides the surface inside of. */
    fun middle(frame: Float): Float = if (frame <= 0f) Half else (offset + frame / 2f) / frame
}

internal fun sheetRise(window: Int, height: Int, halfway: Boolean, offset: Float): Float {
    val rest = if (halfway) minOf(height, window / 2) else height
    val up = window - offset
    return if (rest <= 0) 0f else if (up >= rest - ArrivedPx) 1f else (up / rest).coerceAtLeast(0f)
}

/**
 * Material keeps its sheet springs to itself, and they are quicker than Loop's. A spring in slower time is a softer
 * spring, so its own moves run at the pace that gives them Loop's stiffness; drag, Back and focus stay Material's.
 */
private suspend fun atPace(material: Float, loop: Float, move: suspend () -> Unit) {
    val system = currentCoroutineContext()[MotionDurationScale]?.scaleFactor ?: 1f
    val slower = object : MotionDurationScale { override val scaleFactor = system * sqrt(material / loop) }
    withContext(slower) { move() }
}

/** Takes the opening over from Material, which starts it in the frame after it has measured the sheet. */
@OptIn(ExperimentalMaterial3Api::class)
internal suspend fun SheetState.riseAtPace() {
    snapshotFlow { hasExpandedState }.first { it }
    repeat(MaterialStartFrames) { withFrameNanos { } }
    atPace(MaterialShowStiffness, AppMotion.SheetInStiffness) { show() }
}

/** True once the sheet is out of sight, false when a finger took it back. */
@OptIn(ExperimentalMaterial3Api::class)
internal suspend fun SheetState.sinkAtPace(rise: BottomRise): Boolean = coroutineScope {
    val sinking = launch { atPace(MaterialHideStiffness, AppMotion.SheetOutStiffness) { hide() } }
    val watching = launch {
        snapshotFlow { rise.gone }.first { it }
        sinking.cancel()
    }
    sinking.join()
    watching.cancel()
    rise.gone || !isVisible
}

/**
 * Material asks before it hides the sheet on Back and on a tap outside, and then plays its own quick exit. For a
 * sheet at rest the answer is no, and the sheet [leaves][onLeave] at its own pace. One under a finger stays Material's.
 */
@Stable
internal class SheetGate {
    private var leaving = false
    var atRest: () -> Boolean = { false }
    var onLeave: () -> Unit = {}

    fun holds(): Boolean {
        if (leaving || !atRest()) return false
        onLeave()
        return true
    }

    fun open() { leaving = true }
    fun close() { leaving = false }
}

/** A bottom sheet on its way: Material's state, the pace it moves at, and how it leaves. */
@OptIn(ExperimentalMaterial3Api::class)
@Stable
internal class BottomSheetRide(
    val state: SheetState,
    val fade: SheetFade?,
    private val gate: SheetGate,
    private val scope: CoroutineScope,
) {
    val rise = BottomRise { if (state.hasExpandedState) state.requireOffset() else null }

    /** False for a sheet that only fades and for a cover that opens into its page: neither rises. */
    var ownPace = fade == null

    val opacity: Float get() = fade?.opacity ?: 1f
    val progress: Float get() = fade?.opacity ?: rise.progress
    val atRest: Boolean get() = fade != null || (ownPace && rise.progress >= 1f)

    fun leave(exit: SheetExit) {
        scope.launch {
            gate.open()
            try {
                if (sink()) exit.complete()
            } finally {
                // A reverse drag or a layout change may cancel hide before Hidden.
                exit.cancel()
                gate.close()
                if (state.isVisible) fade?.returnTo(scope)
            }
        }
    }

    private suspend fun sink(): Boolean {
        fade?.leave()
        if (ownPace) return state.sinkAtPace(rise)
        state.hide()
        return !state.isVisible
    }
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
internal fun rememberBottomSheetRide(exit: SheetExit, expandable: Boolean, dismissEnabled: Boolean): BottomSheetRide {
    val canDismiss by rememberUpdatedState(dismissEnabled)
    val gate = remember { SheetGate() }
    val state = rememberModalBottomSheetState(
        skipPartiallyExpanded = !expandable,
        confirmValueChange = { target -> target != SheetValue.Hidden || (canDismiss && !gate.holds()) },
    )
    val fade = rememberSheetFade()
    val scope = rememberCoroutineScope()
    val zooms = LocalSheetZoom.current != null
    val ride = remember(state, fade) { BottomSheetRide(state, fade, gate, scope) }
    ride.ownPace = fade == null && !zooms
    ride.rise.halfway = expandable
    SideEffect {
        gate.atRest = ride::atRest
        gate.onLeave = { if (exit.schedule()) ride.leave(exit) }
    }
    LaunchedEffect(ride) { if (ride.ownPace) state.riseAtPace() }
    return ride
}

/** The sheet with animations switched off: it stands in its place and fades. */
@Stable
internal class SheetFade {
    private val shown = Animatable(0f)
    val opacity: Float get() = shown.value

    suspend fun arrive() { fadeWithAnimationsOff { shown.animateTo(1f, it) } }
    suspend fun leave() { fadeWithAnimationsOff { shown.animateTo(0f, it) } }

    /** The close was called off: the sheet is still there. */
    fun returnTo(scope: CoroutineScope) { scope.launch { arrive() } }
}

@Composable
internal fun rememberSheetFade(): SheetFade? {
    val fade = remember { if (animationsOff()) SheetFade() else null }
    LaunchedEffect(fade) { fade?.arrive() }
    return fade
}

/** The slid-down surface draws below this frame, so the layer it fades in covers all of it. */
internal fun Modifier.fadesWith(fade: SheetFade?): Modifier = if (fade == null) {
    this
} else {
    drawWithContent {
        if (fade.opacity >= 1f) {
            drawContent()
            return@drawWithContent
        }
        val all = Rect(0f, -size.height, size.width, size.height * SlideRoom)
        drawContext.canvas.saveLayer(all, Paint().apply { alpha = fade.opacity })
        drawContent()
        drawContext.canvas.restore()
    }
}

// Material 3's standard motion scheme: the default spatial spring opens a sheet, the fast effects one hides it.
private const val MaterialShowStiffness = 700f
private const val MaterialHideStiffness = 3800f
private const val MaterialStartFrames = 2
private const val ArrivedPx = 0.5f
private const val GonePx = 8f
private const val SlideRoom = 40f
private const val Half = 0.5f
