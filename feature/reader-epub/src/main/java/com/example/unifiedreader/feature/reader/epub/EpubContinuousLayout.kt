package com.example.unifiedreader.feature.reader.epub

import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.publication.epub.EpubLayout
import org.readium.r2.shared.publication.presentation.presentation

internal fun Publication.isEpubContinuousScroll(layoutMode: EpubReaderLayoutMode): Boolean =
    layoutMode == EpubReaderLayoutMode.Scroll && metadata.presentation.layout != EpubLayout.FIXED

/** An offset from the top of a reading-order item stays stable when an earlier neighbour finishes loading. */
internal data class EpubScrollAnchor(val resource: Int, val offset: Int)

internal data class EpubScrollSlice(val resource: Int, val y: Int, val height: Int, val scroll: Int) {
    /** Space before or after a chapter moves with it. Never pad the device viewport. */
    fun placeText(top: Int, textHeight: Int, viewport: Int): EpubScrollSlice {
        val textY = y - scroll + top
        val offset = (-textY).coerceIn(0, (textHeight - viewport).coerceAtLeast(0))
        return copy(y = textY + offset, height = minOf(textHeight, viewport), scroll = offset)
    }
}

/** Heights are in device pixels. Stop at an unloaded neighbour rather than guessing its extent. */
internal class EpubContinuousLayout(
    private val heights: Map<Int, Int>,
    private val last: Int,
    private val viewport: Int,
) {
    fun move(anchor: EpubScrollAnchor, delta: Int): EpubScrollAnchor {
        var index = anchor.resource
        // A short final chapter shares the screen with the preceding text. If the next
        // neighbour is still loading, keep the visible pages filled until it arrives.
        var position = anchor.offset + minOf(delta, availableForward(anchor))
        while (position < 0 && heights.containsKey(index - 1)) {
            position += heights.getValue(--index)
        }
        while (position >= heights.getValue(index) && heights.containsKey(index + 1)) {
            position -= heights.getValue(index++)
        }
        return EpubScrollAnchor(index, position.coerceIn(0, heights.getValue(index) - 1))
    }

    private fun availableForward(anchor: EpubScrollAnchor): Int {
        var index = anchor.resource
        var distance = -anchor.offset - viewport
        while (index <= last) {
            val extent = heights[index++] ?: break
            distance += extent
        }
        return distance.coerceAtLeast(0)
    }

    /** At most one screen of each document is drawn, even for very long chapters. */
    fun slices(anchor: EpubScrollAnchor): List<EpubScrollSlice> = buildList {
        var top = -anchor.offset
        var index = anchor.resource
        while (top < viewport) {
            val extent = heights[index] ?: break
            val scroll = (-top).coerceIn(0, (extent - viewport).coerceAtLeast(0))
            add(EpubScrollSlice(index, top + scroll, minOf(extent, viewport), scroll))
            top += extent
            index++
        }
    }

    fun atEnd(anchor: EpubScrollAnchor): Boolean {
        var available = -anchor.offset
        return (anchor.resource..last).all { index ->
            available += heights[index] ?: return@all false
            available <= viewport
        }
    }
}
