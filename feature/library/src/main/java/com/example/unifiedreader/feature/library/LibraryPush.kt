package com.example.unifiedreader.feature.library

import androidx.compose.animation.EnterExitState
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.LinearOutSlowInEasing
import androidx.compose.animation.core.Transition
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.background
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.State
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.CompositingStrategy
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.drawscope.clipRect
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.LocalWindowInfo
import androidx.compose.ui.unit.LayoutDirection
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.inRailOrder
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppScreenVisibility
import com.example.unifiedreader.ui.components.appSheetPaper
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Which way the books go: up and down or sideways, and whether the new ones come from below or the end. */
internal data class LibraryPush(val vertical: Boolean, val forward: Boolean)

internal fun libraryPush(from: SourceType, to: SourceType, order: List<SourceType>, listSlidesUp: Boolean): LibraryPush {
    val rail = SourceType.entries.inRailOrder(order)
    return LibraryPush(vertical = !listSlidesUp, forward = rail.indexOf(to) > rail.indexOf(from))
}

private val LocalLibraryPush = compositionLocalOf<LibraryPush?> { null }

// Both pages need the last selection, even if the previous push hasn't finished.
@Composable
fun rememberPreviousLibrary(source: SourceType): SourceType {
    val last = remember { mutableStateOf(source) }
    val from = remember(source) { last.value }
    SideEffect { last.value = source }
    return from
}

@Composable
fun LibrarySourcePush(
    from: SourceType,
    to: SourceType,
    order: List<SourceType>,
    listSlidesUp: Boolean,
    content: @Composable () -> Unit,
) {
    val push = remember(from, to, order, listSlidesUp) { libraryPush(from, to, order, listSlidesUp) }
    CompositionLocalProvider(LocalLibraryPush provides push, content = content)
}

private val PushSpring = spring(stiffness = 150f, dampingRatio = 1f, visibilityThreshold = 0.0005f)

// The three modifiers below always give the same chain, with no change under way as well: a layer that comes or goes at the start of one
// would leave the list without its paper for a frame.

/** Clip before translating, so the clip stays at the list's edge while the books go past it. */
@Composable
internal fun Modifier.libraryPushedBooks(edge: DrawScope.() -> Float): Modifier {
    val push = LocalLibraryPush.current
    val side = push?.let { LocalAppScreenVisibility.current?.transition?.animateSide(if (it.forward) 1f else -1f) }
    val vertical = push?.vertical == true
    val window = LocalWindowInfo.current
    val end = if (LocalLayoutDirection.current == LayoutDirection.Ltr) 1f else -1f
    return drawWithContent {
        if (side == null) return@drawWithContent drawContent()
        val width = if (vertical) edge() else size.width
        val height = if (vertical) size.height else edge()
        val left = if (layoutDirection == LayoutDirection.Ltr) 0f else size.width - width
        clipRect(left, 0f, left + width, height) { this@drawWithContent.drawContent() }
    }.graphicsLayer {
        val at = side?.value ?: 0f
        translationX = if (vertical) 0f else at * end * window.containerSize.width
        translationY = if (vertical) at * size.height else 0f
    }
}

/** Where the books stand on their way: 0 is their place, 1 a whole page after it, -1 before it. */
@Composable
private fun Transition<EnterExitState>.animateSide(incoming: Float): State<Float> {
    // A reversal changes the destination before the old page has finished leaving. Keep its side until it turns.
    val entry = remember { incoming }
    val exit = remember(targetState) { if (targetState == EnterExitState.PostExit) -incoming else incoming }
    return animateFloat({ PushSpring }, label = "libraryBooks") {
        when (it) {
            EnterExitState.PreEnter -> entry
            EnterExitState.Visible -> 0f
            EnterExitState.PostExit -> exit
        }
    }
}

/**
 * The old colour stays under the arriving one. The arriving one leaves out the place of the [list], from its start and its top on,
 * because the old list still lies there.
 */
@Composable
internal fun Modifier.libraryPushedGround(list: DrawScope.() -> Offset): Modifier {
    val change = LocalAppScreenVisibility.current?.transition
    val opacity = change?.animateFloat({ PushSpring }, label = "libraryGround") { if (it == EnterExitState.PreEnter) 0f else 1f }
    val arrives = change?.currentState == EnterExitState.PreEnter
    val outline = remember { Path() }
    // The ground reaches past the page bounds under the status bar.
    return graphicsLayer {
        alpha = opacity?.value ?: 1f
        compositingStrategy = CompositingStrategy.ModulateAlpha
    }.drawWithContent {
        if (!arrives) return@drawWithContent drawContent()
        val corner = CornerRadius(LibraryListRadius.toPx())
        val at = list()
        val far = size.width * 2
        val left = if (layoutDirection == LayoutDirection.Ltr) at.x else -far
        val right = if (layoutDirection == LayoutDirection.Ltr) far else size.width - at.x
        outline.rewind()
        outline.addRoundRect(RoundRect(left, at.y, right, size.height + 2 * corner.y, corner))
        clipPath(outline, ClipOp.Difference) { this@drawWithContent.drawContent() }
    }
}

/**
 * The list changes in the same two beats as a screen fade, without the scale: what lies on the old one goes, then the new one comes in
 * over it. The old [paper] stays until then, or the books' dark ground would show through.
 */
@Composable
internal fun Modifier.libraryPushedList(paper: @Composable Modifier.() -> Modifier = { this }): Modifier {
    val change = LocalAppScreenVisibility.current?.transition
    val arriving = change?.animateFloat(
        transitionSpec = { tween(AppMotion.screenFadeInMillis, AppMotion.screenFadeOutMillis, LinearOutSlowInEasing) },
        label = "libraryListIn",
    ) { if (it == EnterExitState.PreEnter) 0f else 1f }
    val leaving = change?.animateFloat(
        transitionSpec = { tween(AppMotion.screenFadeOutMillis, easing = LinearEasing) },
        label = "libraryListOut",
    ) { if (it == EnterExitState.PostExit) 0f else 1f }
    return graphicsLayer { alpha = arriving?.value ?: 1f }.paper().graphicsLayer { alpha = leaving?.value ?: 1f }
}

/** A page without books behind its list, an empty library's too, fades as a whole. On the back layer it is the whole sheet. */
@Composable
internal fun Modifier.libraryPushedPage(alone: Boolean): Modifier {
    if (!alone) return this
    // Nothing is in progress here, and that has a colour of its own.
    LendLibraryGround(rememberAppCoverPileState(count = 1), NothingInFront, stays = true)
    val onSheet = LocalAppBackLayer.current != null
    return libraryPushedList { if (onSheet) appSheetPaper() else background(LocalLoopColors.current.background) }
}

private val NothingInFront = listOf(loopCoverTones(null))
