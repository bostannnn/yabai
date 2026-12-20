package com.example.unifiedreader.feature.reader.epub

import org.readium.r2.shared.publication.Locator

/**
 * A passage can move to the second column of a spread. Readium rounds the requested
 * progression to the nearest screen. Open the screen containing it instead, and retain
 * the finer location for the next layout change until the reader actually turns.
 */
internal class EpubReflowPoint(start: Locator?) {
    private var anchor = start?.takeIf {
        it.locations.fragments.isEmpty() && it.text.highlight == null && (it.locations.progression ?: 0.0) > 0.0
    }
    private var pending = true

    fun correction(locator: Locator, page: Int, count: Int): Locator? {
        val target = anchor
        if (target == null || locator.href != target.href || count <= 0) return null
        val expected = ((target.locations.progression ?: 0.0) * count).toInt().coerceIn(0, count - 1)
        val firstLayout = pending
        pending = false
        if (!firstLayout && expected != page) anchor = null
        return if (firstLayout && expected != page) {
            target.copy(locations = Locator.Locations(progression = expected.toDouble() / count))
        } else null
    }

    fun passage(locator: Locator): Locator {
        if (locator.href != anchor?.href) anchor = null
        return anchor ?: locator
    }
}
