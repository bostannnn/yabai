package com.example.unifiedreader.feature.reader.epub

import android.graphics.Rect
import android.view.View
import android.view.ViewTreeObserver
import androidx.core.view.children
import androidx.viewpager.widget.ViewPager
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.publication.ReadingProgression
import kotlin.math.roundToInt

/** Coordinates Readium's existing, bounded resource window. Readium still owns publication
 * access, WebViews, CSS, links, notes, selection and direct navigation.
 */
internal class EpubContinuousReader(
    private val publication: Publication,
) : ViewTreeObserver.OnPreDrawListener {
    private val documents = EpubScrollDocuments(publication)
    private val rtl = publication.metadata.readingProgression == ReadingProgression.RTL
    private val count = publication.readingOrder.size
    private var pager: ViewPager? = null
    private var window: Map<Int, EpubScrollDocument> = emptyMap()
    private var anchor: EpubScrollAnchor? = null
    private var pending: Locator? = null
    private var reported: Locator? = null
    private var end = false
    private val sendLocation = Runnable { publish() }
    var progress = EpubBookProgress(0, emptyList(), emptyList())
    var onPosition: ((Locator, EpubResourcePage, Boolean) -> Unit)? = null
    val enabled: Boolean get() = anchor?.resource?.let(window::containsKey) == true
    private val layout: EpubContinuousLayout
        get() = EpubContinuousLayout(window.mapValues { it.value.height }, count - 1, checkNotNull(pager).height)

    fun bind(view: View) {
        val pages = view.findReaderPager() ?: return
        if (pages.adapter?.count != count || count < 1) return
        pager = pages
        pages.offscreenPageLimit = EpubScrollDocuments.WindowSize
        pages.viewTreeObserver.addOnPreDrawListener(this)
    }

    fun unbind() {
        pager?.removeCallbacks(sendLocation)
        pager?.viewTreeObserver?.takeIf { it.isAlive }?.removeOnPreDrawListener(this)
        pager = null
        onPosition = null
        window = emptyMap()
    }

    fun jump(locator: Locator?) {
        pager?.removeCallbacks(sendLocation)
        pending = locator
        anchor = null
        reported = null
        pager?.invalidate()
    }

    fun refresh(scale: Double) {
        documents.scale = scale
        documents.refresh()
        pager?.invalidate()
    }

    fun locator(): Locator? {
        val here = anchor?.takeIf { enabled } ?: return null
        val extent = window.getValue(here.resource).height
        val link = publication.readingOrder[here.resource]
        return publication.locatorFromLink(link)?.withContinuousProgression(
            here.offset.toDouble() / extent, here.resource, progress, count,
        )
    }

    fun move(delta: Int): Boolean {
        val current = anchor?.takeIf { enabled } ?: return false
        val next = layout.move(current, delta)
        anchor = next
        pager?.apply {
            if (currentItem != next.resource) setCurrentItem(next.resource, false)
            removeCallbacks(sendLocation)
            postDelayed(sendLocation, ReportDelayMs)
            postInvalidateOnAnimation()
        }
        return current != next
    }

    override fun onPreDraw(): Boolean {
        pager?.let(::render)
        return true
    }

    private fun render(pages: ViewPager) {
        val index = pages.currentItem
        val old = window[index]?.height
        window = documents.visibleWindow(pages, rtl)
        val current = window[index] ?: return
        val existing = anchor
        if (existing == null || existing.resource != index) {
            val jump = pending?.takeIf { publication.readingOrderIndexOf(it) == index }
            val ratio = jump?.takeIf { it.locations.fragments.isEmpty() && it.text.highlight == null }
                ?.continuousProgression(index, progress, count)
            val offset = ratio?.let { (it * current.height).roundToInt() } ?: current.web.scrollY
            anchor = EpubScrollAnchor(index, offset.coerceIn(0, current.height - 1))
            pending = null
            pages.post(sendLocation)
        } else if (old == null) {
            // A WebView remeasure can briefly remove the target from the window just as the
            // queued location is published. Retry when it returns without resetting the anchor.
            pages.post(sendLocation)
        } else if (old != current.height) {
            anchor = existing.copy(offset = (existing.offset.toDouble() / old * current.height).roundToInt())
            pages.post(sendLocation)
        }
        display(pages, layout.slices(checkNotNull(anchor)))
    }

    private fun display(pages: ViewPager, slices: List<EpubScrollSlice>) {
        // Position just the view-sized fragment of a long resource. Its WebView scrolls natively
        // until its tail comes into view, then the whole fragment slides up with the next chapter.
        for (page in pages.children) {
            val slice = slices.firstOrNull { window[it.resource]?.page === page }?.let {
                val document = window.getValue(it.resource)
                it.placeText(document.top, document.text, pages.height)
            }
            val x = if (slice == null) 0 else pages.scrollX - page.left
            page.translationX = x.toFloat()
            page.translationY = (slice?.y ?: 0).toFloat()
            val clip = slice?.let { Rect(0, 0, page.width, it.height) }
            if (page.clipBounds != clip) page.clipBounds = clip
            if (slice != null) {
                val web = window.getValue(slice.resource).web
                if (web.scrollY != slice.scroll) web.scrollTo(0, slice.scroll)
            }
        }
    }

    private fun publish() {
        val here = locator() ?: return
        val reachedEnd = layout.atEnd(checkNotNull(anchor))
        if (here == reported && end == reachedEnd) return
        reported = here
        end = reachedEnd
        val extent = window.getValue(checkNotNull(anchor).resource).height
        val height = checkNotNull(pager).height.coerceAtLeast(1)
        val page = EpubResourcePage(checkNotNull(anchor).offset / height, (extent + height - 1) / height)
        onPosition?.invoke(here, page, reachedEnd)
    }

    companion object {
        private const val ReportDelayMs = 100L
    }
}
