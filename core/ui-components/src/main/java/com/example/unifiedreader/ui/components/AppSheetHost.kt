package com.example.unifiedreader.ui.components

import androidx.compose.animation.core.animate
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableFloatStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.RoundRect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.geometry.lerp
import androidx.compose.ui.graphics.ClipOp
import androidx.compose.ui.graphics.Outline
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.clipPath
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.theme.AppMotion
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Where the sheet of a page begins, counted from the page's start edge and the status bar's lower edge, in pixels. A
 * page that shows the back layer beside or above its sheet says so here; without a word the sheet fills the page. A sheet
 * that goes over the rail begins before the page does.
 */
@Stable
class AppSheetPlace {
    var edge by mutableStateOf<(() -> Offset)?>(null)
    internal val at: Offset get() = edge?.invoke() ?: Offset.Zero

    // At the rail a sliding page already needs touches on both sides of its handle.
    // Beyond it the sheet also draws the band behind the clock. Ordinary pages stay clipped.
    internal val clipAtRail: Boolean get() = edge == null || at.x > 0f

    // A pane beside the list paints its own ground. Even the fill would show through its smoothed corner.
    internal fun paperAt(corner: Offset): Offset? = if (at.x == 0f) corner else null
}

val LocalAppSheetPlace = staticCompositionLocalOf<AppSheetPlace?> { null }

object AppScreenSheetDefaults {
    /** The sheet's one round corner, at its top and the start. */
    val corner: Dp = 28.dp
}

/**
 * The top-level screens. In a window with the rail ([LocalAppBackLayer]) each is a sheet on the back layer: from one to
 * the next the colour stays, the sheet's edge goes to its new place and only what lies on it changes. A screen that
 * [hasOwnSheet] draws the sheet itself. Elsewhere the screens change on the plain fade-through.
 *
 * It is as large as the window, and the pages begin at [LocalAppRailRoom]; [edges] is what the bars and a cutout take of them.
 */
@Composable
fun <S> AppSheetHost(
    screen: S,
    edges: PaddingValues,
    hasOwnSheet: (S) -> Boolean,
    modifier: Modifier = Modifier,
    back: AppScreenBack<S>? = null,
    content: @Composable (S) -> Unit,
) {
    val layer = LocalAppBackLayer.current
    val change = remember { SheetChange() }
    val top = with(LocalDensity.current) { edges.calculateTopPadding().toPx() }
    val rail = LocalAppRailRoom.current
    val start = with(LocalDensity.current) { Offset(rail.toPx(), 0f) }
    LaunchedEffect(change, change.turns) { change.go() }
    if (layer != null) SheetCorner(layer, change, start, top)
    AppScreenHost(
        screen = screen,
        modifier = modifier.onSizeChanged { change.width = it.width }
            .then(if (layer == null) Modifier else Modifier.paper { if (change.isMoving) start + change.now(top) else null }),
        back = back,
        transitionFor = { _, to ->
            when {
                layer == null -> AppScreenTransition.FadeThrough
                hasOwnSheet(to) -> AppScreenTransition.SheetOut
                else -> AppScreenTransition.SheetIn
            }
        },
    ) { shown ->
        val place = remember { AppSheetPlace() }
        if (layer != null) change.Follow(place)
        val sheet = when {
            layer == null -> Modifier
            hasOwnSheet(shown) -> Modifier.besideSheet(change, place, start, top)
            else -> {
                val corner = start + Offset(0f, top)
                val outline = remember(corner) { SheetShape(corner) }
                Modifier.besideSheet(change, place, start, top)
                    .paper { place.paperAt(corner) }
                    .graphicsLayer {
                        shape = outline
                        clip = place.clipAtRail
                    }
            }
        }
        CompositionLocalProvider(LocalAppSheetPlace provides place) {
            Box(Modifier.fillMaxSize().then(sheet).padding(start = rail)) { content(shown) }
        }
    }
}

/** The back layer is only drawn where the sheet leaves it free, and all of it while two pages are there. */
@Composable
private fun SheetCorner(layer: AppBackLayer, change: SheetChange, start: Offset, top: Float) {
    DisposableEffect(layer, change, start, top) {
        val corner: DrawScope.() -> Offset? = {
            if (change.pages > 1 || change.width == 0) null
            else change.now(top).let { Offset(size.width - change.width + start.x + it.x, it.y) }
        }
        layer.sheetCorner = corner
        layer.change = change
        onDispose {
            if (layer.sheetCorner === corner) layer.sheetCorner = null
            if (layer.change === change) layer.change = null
        }
    }
}

/** The sheet's edge between two pages. [now] changes with every frame: read it only while drawing. */
@Stable
internal class SheetChange {
    private var place by mutableStateOf<AppSheetPlace?>(null)
    private var from by mutableStateOf(Offset.Zero)
    private var share by mutableFloatStateOf(1f)
    private var gesture by mutableStateOf<AppScreenBackGesture?>(null)
    var width by mutableIntStateOf(0)
    var pages by mutableIntStateOf(0)
        private set
    var turns by mutableIntStateOf(0)
        private set

    val isMoving: Boolean get() = share < 1f

    private fun edge(): Offset {
        val to = place?.at ?: Offset.Zero
        return if (share >= 1f) to else lerp(from, to, share)
    }

    fun now(top: Float): Offset = edge() + Offset(0f, top)

    /** The page of [next] is the one on screen from now on. After a swipe back it is there already. */
    fun arrive(next: AppSheetPlace, moves: Boolean) {
        if (next === place) return
        from = edge()
        share = if (place == null || !moves) 1f else 0f
        place = next
        turns++
    }

    suspend fun go() {
        if (isMoving) animate(share, 1f, animationSpec = AppMotion.sheetEdge()) { value, _ -> share = value }
    }

    @Composable
    fun Follow(place: AppSheetPlace) {
        val leaving = LocalAppScreenLeaving.current
        val swipe = LocalAppScreenBackGesture.current
        SideEffect {
            gesture = swipe
            if (!leaving) arrive(place, moves = gesture?.follows != true && !animationsOff())
        }
        DisposableEffect(Unit) {
            pages++
            onDispose { pages-- }
        }
    }
}

/** The paper of a sheet whose corner is at the offset, on under the window's other edges. */
@Composable
private fun Modifier.paper(at: () -> Offset?): Modifier {
    val colors = LocalLoopColors.current
    val pattern = rememberGroundPattern()
    return drawBehind {
        val sheet = sheetAt(at() ?: return@drawBehind, size, layoutDirection, this)
        val corner = sheet.topLeftCornerRadius
        val place = Offset(sheet.left, sheet.top)
        val paper = Size(sheet.width, sheet.height)
        drawRoundRect(colors.background, place, paper, corner)
        if (pattern != null) drawRoundRect(pattern, place, paper, corner)
        drawRoundRect(colors.hair, place, paper, corner, style = Stroke(1.dp.toPx()))
    }
}

/**
 * While the sheet's edge moves, a page is seen where both agree: what lies on its own sheet only on the moving one, and
 * what lies on the back layer only beside it. So the sheet slides over the books instead of fading with them.
 */
private fun Modifier.besideSheet(change: SheetChange, place: AppSheetPlace, start: Offset, top: Float): Modifier {
    val hidden = Path()
    return drawWithContent {
        if (!change.isMoving) return@drawWithContent drawContent()
        hidden.rewind()
        hidden.fillType = PathFillType.EvenOdd
        hidden.addRoundRect(sheetAt(start + change.now(top), size, layoutDirection, this))
        hidden.addRoundRect(sheetAt(start + place.at + Offset(0f, top), size, layoutDirection, this))
        clipPath(hidden, ClipOp.Difference) { this@drawWithContent.drawContent() }
    }
}

/** How far the sheet goes on outside the page, in corners: past a cutout. */
private const val Outside = 4

/** With four corners alike it is an outline Android fills and clips without a mask. Three lie outside, also behind a cutout. */
private fun sheetAt(corner: Offset, page: Size, direction: LayoutDirection, density: Density): RoundRect {
    val round = with(density) { AppScreenSheetDefaults.corner.toPx() }
    val far = Outside * round
    val left = if (direction == LayoutDirection.Ltr) corner.x else -far
    val right = if (direction == LayoutDirection.Ltr) page.width + far else page.width - corner.x
    return RoundRect(left, corner.y, right, page.height + far, CornerRadius(round))
}

private class SheetShape(private val corner: Offset) : Shape {
    override fun createOutline(size: Size, layoutDirection: LayoutDirection, density: Density): Outline =
        Outline.Rounded(sheetAt(corner, size, layoutDirection, density))
}

/** A screen's bar that lies on its sheet, beginning at the sheet's top: while the sheet moves it isn't seen beside it. */
@Composable
fun Modifier.appBarOnSheet(): Modifier {
    val layer = LocalAppBackLayer.current ?: return this
    val sheet = remember { Path() }
    return drawWithContent {
        val change = layer.change
        if (change == null || !change.isMoving) return@drawWithContent drawContent()
        sheet.rewind()
        sheet.addRoundRect(sheetAt(change.now(0f), size, layoutDirection, this))
        clipPath(sheet) { this@drawWithContent.drawContent() }
    }
}

/** Keeps what a bar draws within the sheet's round corner. */
internal fun DrawScope.insideSheet(onSheet: Boolean, draw: DrawScope.() -> Unit) {
    if (!onSheet) return draw()
    val sheet = Path().apply { addRoundRect(sheetAt(Offset.Zero, size, layoutDirection, this@insideSheet)) }
    clipPath(sheet) { draw() }
}

/** The paper of a page that has the whole sheet for itself but draws it itself: its box begins at the sheet's corner. */
@Composable
fun Modifier.appSheetPaper(): Modifier = paper { Offset.Zero }
