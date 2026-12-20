package com.example.unifiedreader.feature.reader.epub

import android.graphics.Rect
import android.view.View
import androidx.core.view.children
import androidx.viewpager.widget.ViewPager
import com.example.unifiedreader.feature.reader.core.curl.PageCurlTarget
import kotlin.coroutines.resume
import kotlinx.coroutines.delay
import kotlinx.coroutines.suspendCancellableCoroutine
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.publication.ReadingProgression

/**
 * Readium paginates each resource separately. When two adjacent resources each fit entirely
 * in one column, show the next live WebView in the unused half of the spread. Never copy text
 * or crop a longer document. Unknown layouts fall back to ordinary Readium pagination.
 */
internal class EpubFacingPages(private val publication: Publication) {
    private val rtl = publication.metadata.readingProgression == ReadingProgression.RTL
    private val history = mutableSetOf<Int>()
    private var pair: Pair<View, View>? = null
    private var index: Int? = null

    var atResourceStart = false
    val isPaired: Boolean get() = pair != null

    fun reset() {
        clear()
        history.clear()
    }

    fun clear() {
        pair?.let { (left, right) ->
            left.clipBounds = null
            right.clipBounds = null
            right.translationX = 0f
        }
        pair = null
        index = null
    }

    suspend fun show(navigator: EpubNavigatorFragment, resource: Int): Boolean {
        val pager = navigator.publicationView.findReaderPager()
        val count = publication.readingOrder.size
        if (resource !in 0 until count - 1 || pager?.adapter?.count != count) return false
        val pages = pager.awaitNeighbours()
        val fits = pages != null && pages.first.fitsOneColumn() && pages.second.fitsOneColumn()
        val stillVisible = navigator.isAdded && pager.neighbours() == pages
        return if (pages != null && fits && stillVisible) {
            place(pages.first, pages.second, resource)
            true
        } else false
    }

    private suspend fun ViewPager.awaitNeighbours(): Pair<View, View>? {
        // The pager can still be settling when the pagination event arrives.
        repeat(LoadAttempts) {
            neighbours()?.let { return it }
            delay(LoadDelayMillis)
        }
        return null
    }

    private fun ViewPager.neighbours(): Pair<View, View>? {
        if (width <= 0 || !isAttachedToWindow) return null
        val offset = if (rtl) -width else width
        val first = children.firstOrNull { it.left == scrollX }
        val next = children.firstOrNull { it.left == scrollX + offset }
        return if (first != null && next?.findReaderWebView()?.progress == Loaded) first to next else null
    }

    private suspend fun View.fitsOneColumn(): Boolean {
        val web = findReaderWebView() ?: return false
        return suspendCancellableCoroutine { continuation ->
            web.evaluateJavascript(OneColumnScript) { result ->
                if (continuation.isActive) continuation.resume(result == "true")
            }
        }
    }

    private fun place(first: View, next: View, resource: Int) {
        clear()
        val half = first.width / 2
        val start = if (rtl) half else 0
        val bounds = Rect(start, 0, start + half, first.height)
        first.clipBounds = bounds
        next.clipBounds = bounds
        next.translationX = if (rtl) half.toFloat() else -half.toFloat()
        next.findReaderWebView()?.evaluateJavascript(EpubSameFileLinksScript, null)
        pair = first to next
        index = resource
    }

    /** Back up by two resources only when we actually visited that pair. */
    fun turn(fragment: EpubNavigatorFragment, target: PageCurlTarget, animated: Boolean): Boolean {
        val current = publication.readingOrderIndexOf(fragment.currentLocator.value) ?: return false
        val order = publication.readingOrder
        val destination = history.epubFacingDestination(
            current, order.lastIndex, target, index == current, atResourceStart,
        )
        val moved = destination?.let { fragment.go(order[it], animated) } == true
        if (moved && target == PageCurlTarget.Next) history += current
        return moved
    }

    private companion object {
        const val LoadAttempts = 10
        const val LoadDelayMillis = 45L
        const val Loaded = 100
        val OneColumnScript = """
            (function() {
              const root = document.documentElement;
              const css = getComputedStyle(root);
              if (!document.body || !innerWidth || root.scrollWidth > innerWidth + 1 ||
                  css.columnCount !== '2' || css.writingMode !== 'horizontal-tb') return false;
              const range = document.createRange();
              range.selectNodeContents(document.body);
              const box = range.getBoundingClientRect();
              if (!box.width || !box.height) return false;
              return css.direction === 'rtl' ? box.left >= innerWidth / 2 : box.right <= innerWidth / 2;
            })();
        """.trimIndent()
    }
}

internal fun Set<Int>.epubFacingDestination(
    current: Int,
    last: Int,
    target: PageCurlTarget,
    paired: Boolean,
    atStart: Boolean,
): Int? = when (target) {
    PageCurlTarget.Next -> (current + 2).takeIf { paired && it <= last }
    PageCurlTarget.Previous -> (current - 2).takeIf { atStart && it in this }
}
