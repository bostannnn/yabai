package com.example.unifiedreader.ui.theme

import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.FiniteAnimationSpec
import androidx.compose.animation.core.tween
import androidx.compose.animation.core.spring
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.IntOffset
import androidx.compose.ui.unit.dp

/**
 * The app's motion: springs, so an interrupted animation keeps its velocity instead of
 * restarting. Spatial moves things (slides, scale, placement), spatialFast is the small
 * feedback under a finger, effects changes opacity and color, sheetIn and sheetOut carry a sheet.
 * Compose finishes every one of them at once when the system animator scale is 0.
 */
object AppMotion {
    fun <T> spatial(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 0.8f, stiffness = 380f, visibilityThreshold = visibilityThreshold)

    fun <T> spatialFast(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 0.6f, stiffness = 800f, visibilityThreshold = visibilityThreshold)

    fun <T> effects(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = 1600f, visibilityThreshold = visibilityThreshold)

    const val SheetInStiffness = 112f
    const val SheetOutStiffness = 125f

    /** A sheet comes in from its edge over about half a second, and the page behind steps back with it. */
    fun <T> sheetIn(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 0.94f, stiffness = SheetInStiffness, visibilityThreshold = visibilityThreshold)

    /** It leaves a little sooner and never swings past its edge. */
    fun <T> sheetOut(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = SheetOutStiffness, visibilityThreshold = visibilityThreshold)

    /** The library's list comes up over the books behind it, or goes back down, with the finger's speed and no bounce. */
    fun <T> listFold(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = 190f, visibilityThreshold = visibilityThreshold)

    /** On a wide tablet the list slides over the books beside it. The way is longer, so it takes more time. */
    fun <T> listSlide(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = 110f, visibilityThreshold = visibilityThreshold)

    private const val GridDealMillis = 480

    /** A book keeps its place in sight while the library deals it into a new order. */
    val gridDealEasing = CubicBezierEasing(0.24f, 0.8f, 0.24f, 1f)
    val gridDeal = tween<IntOffset>(durationMillis = GridDealMillis, easing = gridDealEasing)

    /** A folder comes out of the drawer and becomes the page of its list. */
    fun <T> folderOut(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = 78f, visibilityThreshold = visibilityThreshold)

    /** The page goes back into its folder, a little sooner. */
    fun <T> folderBack(visibilityThreshold: T? = null): FiniteAnimationSpec<T> =
        spring(dampingRatio = 1f, stiffness = 125f, visibilityThreshold = visibilityThreshold)

    /** A screen change first fades the outgoing screen out over this, linearly. */
    const val screenFadeOutMillis: Int = 90

    /** Then the incoming screen fades in over this. */
    const val screenFadeInMillis: Int = 210

    /** A fade-through's incoming screen grows from this scale to 1. */
    const val fadeThroughInitialScale: Float = 0.96f

    /** A shared-axis change slides both screens this far, forward toward the start edge. */
    val sharedAxisOffset: Dp = 30.dp

    /** On the back layer the new page comes from this far beside its place on the sheet. */
    val sheetChangeOffset: Dp = 28.dp

    /** The sheet's edge on its way from one place of the rail to the next, without a bounce. */
    fun <T> sheetEdge(visibilityThreshold: T? = null): FiniteAnimationSpec<T> = listFold(visibilityThreshold)

    /** Covers, chips and buttons shrink to this while pressed. */
    const val pressedScale: Float = 0.962f

    /** A pressed pill button rounds toward a square with corners this size. */
    val pressedCornerRadius: Dp = 14.dp

    /**
     * Predictive back, at full progress: the screen or panel being left has moved this far
     * (screens with the finger, panels toward their own edge)...
     */
    val predictiveBackShift: Dp = 60.dp

    /** ...has shrunk by this fraction... */
    const val predictiveBackShrink: Float = 0.12f

    /** ...and a screen has rounded its corners to this. */
    val predictiveBackCornerRadius: Dp = 28.dp

    /** The screen underneath grows from this scale to 1 as the gesture goes. */
    const val predictiveBackUnderneathScale: Float = 0.94f
}
