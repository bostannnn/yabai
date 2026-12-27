package com.example.unifiedreader.ui.components

import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.util.lerp
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

internal class BookGeometry(
    val screen: Size,
    val density: Float,
    val thin: Boolean,
    val rightToLeft: Boolean,
    val spread: Boolean,
) {
    val way = if (rightToLeft) -1f else 1f
    private val wide = screen.width >= AppWindowWidth.MediumMinDp * density
    private val width = minOf((if (wide) Tablet else Phone) * density, screen.height * HeightLimit / Aspect)
    private val shift = if (wide) width * TabletShift else PhoneShift * density
    val held = Rect(
        Offset(
            (screen.width - width) / 2 + way * shift,
            (screen.height - width * Aspect) / 2 - if (wide) 0f else Raise * density,
        ),
        Size(width, width * Aspect),
    )
    private val slot = if (spread) screen.width / 2 else screen.width
    private val w = if (thin) minOf(slot, screen.height / Aspect) else slot
    private val h = if (thin) w * Aspect else screen.height
    val page = Rect(
        Offset((screen.width - w) / 2 + if (spread) way * w / 2 else 0f, (screen.height - h) / 2),
        Size(w, h),
    )
}

/** Scratch space for a single draw. No frame retains the preceding pose. */
internal class AppBookFilmFrame(val geometry: BookGeometry) {
    var lift = 0f
    var open = 0f
    var read = 0f
    var arch = 0f
    var rotationX = 0f
    var rotationY = 0f
    var thickness = 0f
    var corner = 0f
    var ground = 0f
    var board = 0f
    var shade = 0f
    var jacket = 0f
    var dim = 0f
    var paper = 0f

    /** On a comic's first page the cover is the page. It doesn't turn away from itself, it dissolves while it grows. */
    var isFirstPage = false
    var cover = 1f
    val leaves = FloatArray(if (geometry.thin) 0 else LeafCount)
    val volume get() = Rect(Offset(left, top), Size(width, height))
    var left = 0f
    var top = 0f
    var width = 0f
    var height = 0f
    private val seen = FloatArray(CornerCount * 2)
    private var sinX = 0.0
    private var cosX = 1.0
    private var sinY = 0.0
    private var cosY = 1.0

    fun at(
        progress: Float, from: Rect, offset: Offset = Offset.Zero,
        held: Rect = geometry.held, page: Rect = geometry.page,
    ): AppBookFilmFrame {
        lift = sway(progress, 0f, LiftEnd)
        open = sway(progress, OpenStart, OpenEnd)
        read = sway(progress, if (isFirstPage) CoverReadStart else ReadStart, 1f)
        arch = if (progress > 0f && progress < ArchEnd) sin(PI * progress / ArchEnd).toFloat() else 0f
        val px = geometry.density
        left = mix(from.left - offset.x, held.left, page.left)
        top = mix(from.top - offset.y, held.top, page.top) - Rise * px * arch
        width = mix(from.width, held.width, page.width)
        height = mix(from.height, held.height, page.height)
        rotationX = Tilt * arch * (1f - read)
        rotationY = Twist * geometry.way * arch * (1f - read)
        sinX = sin(rotationX * Radians)
        cosX = cos(rotationX * Radians)
        sinY = sin(rotationY * Radians)
        cosY = cos(rotationY * Radians)
        thickness = if (geometry.thin) 0f else (Block * lift + 2f) * px * (1f - read)
        corner = (if (geometry.thin) 1f else Round) * px * (1f - read)
        ground = bookRamp(lift, 0f, ShadowIn) * (1f - bookRamp(read, ShadowOut, 1f))
        board = if (geometry.thin) 0f else 1f - bookRamp(read, BoardStart, ShadowOut)
        dim = Dim * bookRamp(progress, 0f, DimEnd)
        paper = if (geometry.thin) bookRamp(read, PaperStart, PaperEnd) else 0f
        jacket = if (isFirstPage) 0f else CoverTurn * open
        cover = if (isFirstPage) 1f - bookRamp(read, 0f, Dissolved) else 1f
        for (index in leaves.indices) {
            val lag = Stagger * index
            leaves[index] = LeafTurn * sway(progress, LeafStart + lag, LeafEnd + lag)
        }
        val last = if (leaves.isEmpty()) jacket else leaves.last()
        val gutter = if (isFirstPage) 0f else SheetShade
        shade = gutter * (cos(last * Radians).toFloat() + 1f) / 2 * (1f - bookRamp(read, PaperEnd, 1f))
        return this
    }

    /** The book as it lies there, with the open cover beside it. */
    fun holds(point: Offset): Boolean {
        val cover = -cos(jacket * Radians).toFloat().coerceAtMost(0f) * width
        val book = if (geometry.rightToLeft) volume.copy(right = left + width + cover) else volume.copy(left = left - cover)
        return book.contains(point)
    }

    private fun mix(start: Float, middle: Float, end: Float) = lerp(lerp(start, middle, lift), end, read)

    /** Local hinge, volume centre, then the window's one perspective camera. */
    fun project(panel: BookPanel, corners: FloatArray) {
        val angle = if (panel == BookPanel.Jacket) jacket else leaves.getOrElse(panel.leaf) { 0f }
        val z = depth(panel)
        val c = cos(angle * Radians).toFloat()
        val s = sin(angle * Radians).toFloat()
        for (i in 0 until CornerCount) {
            val u = if (i == 1 || i == 2) 1f else 0f
            val v = if (i >= 2) 1f else 0f
            val x = u * width
            val y = v * height
            val point = when (panel) {
                BookPanel.ForeEdge -> camera(width, y, (u - 1f) * thickness)
                BookPanel.Foot -> camera(x, height, (v - 1f) * thickness)
                BookPanel.Board -> camera(x + (x - width / 2) * BoardX, y + (y - height / 2) * BoardY, z)
                else -> camera(x * c - z * s, y, x * s + z * c)
            }
            corners[i * 2] = point.x
            corners[i * 2 + 1] = point.y
        }
    }

    /** Which side of a turning leaf is seen. The book itself is turned, so the leaf's own angle doesn't tell. */
    fun showsFront(panel: BookPanel): Boolean {
        project(panel, seen)
        val across = Offset(seen[2] - seen[0], seen[TopRightY] - seen[1])
        val down = Offset(seen[BottomLeft] - seen[0], seen[BottomLeft + 1] - seen[1])
        return (across.x * down.y - across.y * down.x) * geometry.way > 0f
    }

    private fun depth(panel: BookPanel) = when (panel) {
        BookPanel.Board, BookPanel.Shadow -> -thickness
        BookPanel.Jacket -> 2f * geometry.density * lift
        else -> if (panel.leaf >= 0) (TopLeaf - LeafGap * panel.leaf) * geometry.density * lift else 0f
    }

    private fun camera(x: Float, y: Float, z: Float): Offset {
        val dx = (x - width / 2) * geometry.way
        val dy = y - height / 2
        val turned = z * cosY - dx * sinY
        val depth = dy * sinX + turned * cosX
        val distance = Camera * geometry.density
        val scale = distance / (distance - depth).coerceAtLeast(1.0)
        val cx = geometry.screen.width / 2
        val cy = geometry.screen.height * Horizon
        val px = left + width / 2 + dx * cosY + z * sinY
        val py = top + height / 2 + dy * cosX - turned * sinX
        return Offset((cx + (px - cx) * scale).toFloat(), (cy + (py - cy) * scale).toFloat())
    }
}

internal enum class BookPanel(val leaf: Int = -1) {
    Shadow, Board, ForeEdge, Foot, Sheet, Title(0), Chapter(1), Last(2), Jacket,
}

internal fun bookRamp(value: Float, start: Float, end: Float): Float {
    val t = ((value - start) / (end - start)).coerceIn(0f, 1f)
    return t * t * (Smooth - 2f * t)
}

private fun sway(value: Float, start: Float, end: Float) =
    ((1.0 - cos(PI * ((value - start) / (end - start)).coerceIn(0f, 1f))) / 2).toFloat()

internal fun leafShade(angle: Float, front: Boolean): Float {
    val turn = sin(angle * Radians).toFloat()
    return if (front) FrontBase + FrontShade * turn else BackBase + BackShade * turn
}

internal const val CornerCount = 4
internal const val TopRightY = 3
internal const val BottomLeft = 6
internal const val Radians = PI / 180
internal const val LeafTurn = 178.6f
private const val Smooth = 3f
private const val Tablet = 268f
private const val Phone = 224f
private const val HeightLimit = 0.7f
private const val Aspect = 1.5f
private const val TabletShift = 0.16f
private const val PhoneShift = 26f
private const val Raise = 14f
private const val LiftEnd = 0.38f
private const val OpenStart = 0.2f
private const val OpenEnd = 0.62f
private const val ReadStart = 0.56f
private const val CoverReadStart = 0.24f
private const val ArchEnd = 0.52f
private const val Rise = 10f
private const val Tilt = 7f
private const val Twist = -19f
private const val Block = 15f
private const val Round = 5f
private const val ShadowIn = 0.7f
private const val ShadowOut = 0.5f
private const val BoardStart = 0.1f
private const val Dim = 0.6f
private const val DimEnd = 0.36f
private const val PaperStart = 0.02f
private const val PaperEnd = 0.8f
private const val CoverTurn = 179f
private const val Dissolved = 0.6f
private const val LeafCount = 3
private const val Stagger = 0.06f
private const val LeafStart = 0.33f
private const val LeafEnd = 0.7f
private const val SheetShade = 0.72f
private const val TopLeaf = 1.4f
private const val LeafGap = 0.4f
private const val BoardX = 0.012f
private const val BoardY = 0.01f
private const val Camera = 1900f
private const val Horizon = 0.46f
private const val BackBase = 0.08f
private const val BackShade = 0.34f
private const val FrontBase = 0.05f
private const val FrontShade = 0.3f
