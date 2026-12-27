package com.example.unifiedreader.feature.lists

import androidx.compose.ui.geometry.Rect
import com.example.unifiedreader.ui.components.between
import com.example.unifiedreader.ui.components.flightRamp

/** What the page is seen through: its folder until the page has taken over from it, then more, up to the whole [page]. */
internal fun flightWindow(folder: Rect, page: Rect, progress: Float): Rect =
    between(folder, page, ((progress - FolderHandsOver) / (1f - FolderHandsOver)).coerceAtLeast(0f))

internal fun flightName(progress: Float): Float = flightRamp(progress, 0f, NameLands)

/** How much of the way up the sheet with the books still has to go. */
internal fun sheetBelow(progress: Float): Float = 1f - flightRamp(progress, SheetStarts, 1f)

/** What the flying covers are seen through: the [window] as far as the [sheet], which comes over them from the end. */
internal fun besideSheet(window: Rect, sheet: Rect?, page: Float, progress: Float, ltr: Boolean): Rect {
    if (sheet == null) return window
    val away = sheetBelow(progress) * page
    return if (ltr) {
        window.copy(right = minOf(window.right, sheet.left + away))
    } else {
        window.copy(left = maxOf(window.left, sheet.right - away))
    }
}

/** Everything on the page that the folder doesn't bring. */
internal fun restComes(progress: Float): Float = flightRamp(progress, RestStarts, RestThere)

private const val NameLands = 0.85f
private const val SheetStarts = 0.12f
private const val RestStarts = 0.55f
private const val RestThere = 0.95f
