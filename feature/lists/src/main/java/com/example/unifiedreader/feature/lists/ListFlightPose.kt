package com.example.unifiedreader.feature.lists

import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.util.lerp
import kotlin.math.PI
import kotlin.math.sin

/** 0 before [from], 1 after [to], and soft at both ends between them, as in the prototype. */
internal fun flightRamp(progress: Float, from: Float, to: Float): Float {
    val share = ((progress - from) / (to - from)).coerceIn(0f, 1f)
    return share * share * (SoftEnds - 2f * share)
}

internal fun between(from: Rect, to: Rect, share: Float) = Rect(
    lerp(from.left, to.left, share), lerp(from.top, to.top, share),
    lerp(from.right, to.right, share), lerp(from.bottom, to.bottom, share),
)

/** What the page is seen through: its folder until the page has taken over from it, then more, up to the whole [page]. */
internal fun flightWindow(folder: Rect, page: Rect, progress: Float): Rect =
    between(folder, page, ((progress - FolderHandsOver) / (1f - FolderHandsOver)).coerceAtLeast(0f))

/** The covers leave 5 % after one another and rise in an arc on the way; [arc] is the height of the first one's. */
internal fun flightCover(cover: ListFlightCover, progress: Float, arc: Float): Rect {
    val late = cover.index * CoverDelay
    val share = flightRamp(progress, CoverLeaves + late, CoverLands + late)
    val rise = sin(share * PI).toFloat() * arc * (1f - cover.index * ArcLess)
    return between(cover.from, cover.to, share).translate(0f, -rise)
}

/** How much darker a cover still is than on the page: the ones behind come out of the shade. */
internal fun flightShade(cover: ListFlightCover, progress: Float, shade: Float): Float =
    lerp(shade, if (cover.rank == 0) 0f else if (cover.rank == 1) NearShade else FarShade,
        flightRamp(progress, CoverLeaves + cover.index * CoverDelay, CoverLands + cover.index * CoverDelay))

internal fun flightName(progress: Float): Float = flightRamp(progress, 0f, NameLands)

/** How much of the way up the sheet with the books still has to go. */
internal fun sheetBelow(progress: Float): Float = 1f - flightRamp(progress, SheetStarts, 1f)

/** Everything on the page that the folder doesn't bring. */
internal fun restComes(progress: Float): Float = flightRamp(progress, RestStarts, RestThere)

private const val SoftEnds = 3f
private const val CoverDelay = 0.05f
private const val CoverLeaves = 0.02f
private const val CoverLands = 0.87f
private const val ArcLess = 0.2f
private const val NameLands = 0.85f
private const val SheetStarts = 0.12f
private const val RestStarts = 0.55f
private const val RestThere = 0.95f

private const val NearShade = 0.3f
private const val FarShade = 0.52f
