package com.example.unifiedreader.ui.components

import androidx.activity.BackEventCompat
import androidx.activity.compose.PredictiveBackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.AnimatedVisibilityScope
import androidx.compose.animation.ContentTransform
import androidx.compose.animation.EnterExitState
import androidx.compose.animation.EnterTransition
import androidx.compose.animation.ExitTransition
import androidx.compose.animation.core.animateDp
import androidx.compose.animation.core.Easing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.SeekableTransitionState
import androidx.compose.animation.core.VisibilityThreshold
import androidx.compose.animation.core.rememberTransition
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.scaleIn
import androidx.compose.animation.scaleOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import androidx.compose.runtime.Stable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import kotlin.coroutines.cancellation.CancellationException

/** How an [AppScreenHost] moves from one screen to the next. */
enum class AppScreenTransition {
    /** Between peers (Library, Journal, Settings; opening a book): fade out, then fade up from 0.96. */
    FadeThrough,

    /** One level deeper (a series, a shelf, a settings page): both screens slide toward the start. */
    Forward,

    /** Back up a level: the reverse of [Forward]. */
    Backward,

    /** To a page on the back layer's sheet ([AppSheetHost]): the old one fades, the new one fades in and slides to its place. */
    SheetIn,

    /** Back to the page the sheet belongs to, which stands still: it fades in, and the old one slides the way it came. */
    SheetOut,

    /** A plain cut. */
    None,

    /** The pages animate their own parts through [LocalAppScreenVisibility]. */
    Within,
}

/** The nearest host's page during a [AppScreenTransition.Within] change. Other hosts mask it. */
val LocalAppScreenVisibility = staticCompositionLocalOf<AnimatedVisibilityScope?> { null }

// An interrupted change can leave more than two pages alive. Each keeps its frame until its slot goes.
private class ScreenFrame<F>(var value: F)

/** Where back leads from the current screen of an [AppScreenHost]. */
class AppScreenBack<S>(
    val target: S,
    val onBack: () -> Unit,
)

/**
 * A back gesture on its way to an [AppScreenHost]: the host scrubs its change to the back
 * target while the gesture is in progress. Screens that must do something of their own on back
 * (a reader saving its place) report through [AppScreenBackHandler] instead of the host's own
 * handler.
 */
@Stable
class AppScreenBackGesture internal constructor() {
    /** The host has somewhere to go back to; otherwise the gesture only triggers back. */
    internal var hasBackTarget by mutableStateOf(false)

    /** The change on screen follows a gesture, from its first event until it has settled. */
    internal var follows by mutableStateOf(false)
    internal var active by mutableStateOf(false)
    internal var progress by mutableFloatStateOf(0f)
    internal var edge by mutableIntStateOf(BackEventCompat.EDGE_LEFT)

    internal fun onProgress(event: BackEventCompat) {
        if (!hasBackTarget) return
        follows = true
        active = true
        edge = event.swipeEdge
        progress = event.progress
    }

    /** Released or cancelled: the host finishes the change if the screen changes, else springs back. */
    internal fun onEnd() {
        active = false
    }
}

/** The back gesture of the nearest [AppScreenHost], for [AppScreenBackHandler]. */
val LocalAppScreenBackGesture = staticCompositionLocalOf<AppScreenBackGesture?> { null }

/**
 * True for a screen that an [AppScreenHost] (or one around it) has moved away from: from the
 * moment its screen changes (Back, or a back gesture let go) until the leaving screen is gone.
 * A back gesture still in progress doesn't count, so a cancelled one never sets it.
 */
val LocalAppScreenLeaving = compositionLocalOf { false }

/**
 * Back for a screen inside an [AppScreenHost] that has to run [onBack] itself (and change the
 * host's screen from there): the predictive gesture still animates the host toward its back
 * target, and [onBack] runs when the gesture is let go.
 */
@Composable
fun AppScreenBackHandler(
    enabled: Boolean = true,
    onBack: () -> Unit,
) {
    val gesture = LocalAppScreenBackGesture.current
    val latestOnBack by rememberUpdatedState(onBack)
    PredictiveBackHandler(enabled = enabled) { events ->
        try {
            events.collect { event -> gesture?.onProgress(event) }
            gesture?.onEnd()
            latestOnBack()
        } catch (_: CancellationException) {
            gesture?.onEnd()
        }
    }
}

/**
 * Shows one screen at a time and animates between them: [AppScreenTransition.FadeThrough] between
 * peers and a 30 dp shared-axis slide between levels, as [transitionFor] decides. With [back]
 * set, back is handled here, and a predictive back gesture shows [AppScreenBack.target]
 * underneath while the current screen follows the finger, shrinks and rounds its corners;
 * letting go finishes the change from there, cancelling springs back.
 *
 * Screens with the same [contentKey] share one slot, so changing between them recomposes in
 * place instead of animating.
 */
@Composable
fun <S> AppScreenHost(
    screen: S,
    modifier: Modifier = Modifier,
    back: AppScreenBack<S>? = null,
    contentKey: (S) -> Any? = { it },
    transitionFor: (from: S, to: S) -> AppScreenTransition = { _, _ -> AppScreenTransition.FadeThrough },
    content: @Composable (S) -> Unit,
) {
    AppScreenHost(
        screen = screen,
        frame = Unit,
        modifier = modifier,
        back = back,
        contentKey = contentKey,
        transitionFor = transitionFor,
    ) { shown, _ -> content(shown) }
}

/**
 * [AppScreenHost] for screens drawn from state that changes as the screen changes: a leaving
 * screen keeps the last [frame] it was shown with, so it does not draw the new screen's data
 * while it fades.
 */
@Composable
fun <S, F> AppScreenHost(
    screen: S,
    frame: F,
    modifier: Modifier = Modifier,
    back: AppScreenBack<S>? = null,
    contentKey: (S) -> Any? = { it },
    transitionFor: (from: S, to: S) -> AppScreenTransition = { _, _ -> AppScreenTransition.FadeThrough },
    film: AppScreenFilm<S>? = null,
    content: @Composable (screen: S, frame: F) -> Unit,
) {
    val seekState = remember { SeekableTransitionState(screen) }
    val gesture = remember { AppScreenBackGesture() }
    val run = remember { ScreenFilmRun(seekState) }
    ScreenBack(screen, back, gesture, run, film)

    val shownKey = contentKey(screen)
    val screenTransition = rememberTransition(seekState, label = "AppScreenHost")
    val within = !gesture.follows && seekState.currentState != seekState.targetState &&
        transitionFor(seekState.currentState, seekState.targetState) == AppScreenTransition.Within
    val layoutDirection = LocalLayoutDirection.current
    val density = LocalDensity.current
    val leavingAround = LocalAppScreenLeaving.current
    CompositionLocalProvider(LocalAppScreenBackGesture provides gesture) {
        screenTransition.AnimatedContent(
            modifier = modifier,
            contentKey = contentKey,
            transitionSpec = {
                if (run.playing) {
                    ContentTransform(EnterTransition.None, ExitTransition.KeepUntilTransitionsFinished, run.zIndex, null)
                } else if (gesture.follows) {
                    predictiveBackTransform(gesture.edge, density)
                } else {
                    val kind = transitionFor(initialState, targetState)
                    screenTransform(kind, layoutDirection, density, ExitTransition.KeepUntilTransitionsFinished)
                }
            },
        ) { shown ->
            val current = contentKey(shown) == shownKey
            val held = remember { ScreenFrame(frame) }
            if (current) SideEffect { held.value = frame }
            ScreenPage(gesture.follows && !run.playing, leavingAround || !current, within) {
                content(shown, if (current) frame else held.value)
            }
        }
    }
}

@Composable
private fun <S> ScreenBack(
    screen: S,
    back: AppScreenBack<S>?,
    gesture: AppScreenBackGesture,
    run: ScreenFilmRun<S>,
    film: AppScreenFilm<S>?,
) {
    val latestBack by rememberUpdatedState(back)
    SideEffect {
        gesture.hasBackTarget = back != null
        if (back != null) run.underneath = back.target
    }

    // Screens that handle back themselves (AppScreenBackHandler) sit above this one.
    PredictiveBackHandler(enabled = back != null) { events ->
        try {
            events.collect { event -> gesture.onProgress(event) }
            gesture.onEnd()
            latestBack?.onBack?.invoke()
        } catch (_: CancellationException) {
            gesture.onEnd()
        }
    }

    LaunchedEffect(gesture.active, gesture.progress, screen, film) {
        run.move(screen, latestBack, gesture, film)
    }
}

@Composable
private fun AnimatedVisibilityScope.ScreenPage(
    predictive: Boolean,
    leaving: Boolean,
    within: Boolean,
    content: @Composable () -> Unit,
) {
    // Even a tween from zero to zero would keep a cut on screen for the length of a back gesture.
    val corner by transition.animateDp(
        transitionSpec = { tween(if (predictive) PredictiveBackMillis else 0, easing = WithTheGesture) },
        label = "AppScreenHostCorner",
    ) { state ->
        if (state == EnterExitState.PostExit && predictive) AppMotion.predictiveBackCornerRadius else 0.dp
    }
    Box(Modifier.fillMaxSize().graphicsLayer {
        val radius = corner
        shape = if (radius > 0.dp) RoundedCornerShape(radius) else RectangleShape
        clip = radius > 0.dp
    }) {
        CompositionLocalProvider(
            LocalAppScreenLeaving provides leaving,
            LocalAppScreenVisibility provides if (within) this@ScreenPage else null,
            content = content,
        )
    }
}

/**
 * The change an [AppScreenHost] plays for [kind], for a pane that swaps its own pages in an
 * AnimatedContent (a sheet's sub-page) and should move exactly as a screen does.
 */
fun appScreenTransform(
    kind: AppScreenTransition,
    layoutDirection: LayoutDirection,
    density: Density,
): ContentTransform = screenTransform(kind, layoutDirection, density)

private fun screenTransform(
    kind: AppScreenTransition,
    layoutDirection: LayoutDirection,
    density: Density,
    withinExit: ExitTransition = ExitTransition.None,
): ContentTransform {
    val fadeOut = fadeOut(tween(AppMotion.screenFadeOutMillis, easing = LinearEasing))
    val fadeIn = fadeIn(
        tween(
            durationMillis = AppMotion.screenFadeInMillis,
            delayMillis = AppMotion.screenFadeOutMillis,
            easing = LinearOutSlowInEasing,
        ),
    )
    val towardEnd = if (layoutDirection == LayoutDirection.Ltr) 1 else -1
    val offset = with(density) { AppMotion.sharedAxisOffset.roundToPx() } * towardEnd
    val sheetShift = with(density) { AppMotion.sheetChangeOffset.roundToPx() } * towardEnd
    val slideSpec = AppMotion.spatial(IntOffset.VisibilityThreshold)
    val (enter, exit) = when (kind) {
        AppScreenTransition.FadeThrough ->
            fadeIn + scaleIn(AppMotion.spatial(), initialScale = AppMotion.fadeThroughInitialScale) to fadeOut

        AppScreenTransition.Forward ->
            slideInHorizontally(slideSpec) { offset } + fadeIn to slideOutHorizontally(slideSpec) { -offset } + fadeOut

        AppScreenTransition.Backward ->
            slideInHorizontally(slideSpec) { -offset } + fadeIn to slideOutHorizontally(slideSpec) { offset } + fadeOut

        AppScreenTransition.SheetIn -> slideInHorizontally(slideSpec) { sheetShift } + fadeIn to fadeOut
        AppScreenTransition.SheetOut -> fadeIn to slideOutHorizontally(slideSpec) { sheetShift } + fadeOut
        AppScreenTransition.Within -> EnterTransition.None to withinExit
        AppScreenTransition.None -> EnterTransition.None to ExitTransition.None
    }
    return ContentTransform(targetContentEnter = enter, initialContentExit = exit, sizeTransform = null)
}

/**
 * The change a back gesture scrubs. The gesture's progress covers the first [GestureShare] of
 * it, over which the screen being left (on top) moves, shrinks and rounds in step with the
 * finger; the rest, played once the gesture is let go, fades it out.
 */
private fun predictiveBackTransform(swipeEdge: Int, density: Density): ContentTransform {
    // The screen moves with the finger: right for a swipe from the left edge, left otherwise.
    val direction = if (swipeEdge == BackEventCompat.EDGE_RIGHT) -1 else 1
    val shift = with(density) { AppMotion.predictiveBackShift.roundToPx() } * direction
    val withTheGesture = tween<Float>(PredictiveBackMillis, easing = WithTheGesture)
    val enter = scaleIn(withTheGesture, initialScale = AppMotion.predictiveBackUnderneathScale)
    val exit = slideOutHorizontally(tween(PredictiveBackMillis, easing = WithTheGesture)) { shift } +
        scaleOut(withTheGesture, targetScale = 1f - AppMotion.predictiveBackShrink) +
        fadeOut(tween(PredictiveBackMillis, easing = AfterTheGesture))
    return ContentTransform(
        targetContentEnter = enter,
        initialContentExit = exit,
        targetContentZIndex = -1f,
        sizeTransform = null,
    )
}

/** Runs in step with the gesture and holds once it reaches full progress. */
private val WithTheGesture = Easing { fraction -> (fraction / GestureShare).coerceAtMost(1f) }

/** Waits for the gesture to be let go, then runs over the rest of the change. */
private val AfterTheGesture = Easing { fraction ->
    if (fraction < GestureShare) 0f else (fraction - GestureShare) / (1f - GestureShare)
}

internal const val GestureShare = 0.75f
private const val PredictiveBackMillis = 400
