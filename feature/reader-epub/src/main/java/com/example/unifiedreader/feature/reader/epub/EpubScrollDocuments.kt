package com.example.unifiedreader.feature.reader.epub

import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import androidx.core.view.children
import androidx.viewpager.widget.ViewPager
import org.readium.r2.shared.publication.Link
import org.readium.r2.shared.publication.Publication
import java.util.WeakHashMap
import kotlin.math.max
import kotlin.math.roundToInt

internal const val ChapterStartDp = 75
internal const val ChapterEndDp = 46

internal class EpubChapterBoundaries(publication: Publication) {
    private val last = publication.readingOrder.lastIndex
    private val chapters = buildSet {
        fun collect(link: Link) {
            add(link.url().removeFragment().toString())
            link.children.forEach(::collect)
        }
        publication.tableOfContents.forEach(::collect)
    }
    private val starts = publication.readingOrder.mapIndexed { index, link ->
        index == 0 || chapters.isEmpty() || link.url().removeFragment().toString() in chapters
    }

    fun top(index: Int): Int = if (starts[index]) ChapterStartDp else 0
    fun bottom(index: Int): Int = if (index == last || starts[index + 1]) ChapterEndDp else 0
}

internal data class EpubScrollDocument(
    val page: View,
    val web: WebView,
    val text: Int,
    val top: Int,
    val bottom: Int,
) {
    // Limit the number of views needed to fill a screen in a run of empty title pages.
    val height = max(text + top + bottom, web.height / EpubScrollDocuments.WindowSize)
}

internal fun View.findReaderPager(): ViewPager? = when (this) {
    is ViewPager -> this
    is ViewGroup -> children.firstNotNullOfOrNull { it.findReaderPager() }
    else -> null
}

internal fun View.findReaderWebView(): WebView? = when (this) {
    is WebView -> this
    is ViewGroup -> children.firstNotNullOfOrNull { it.findReaderWebView() }
    else -> null
}

/** Readium 3.1 preloads full-viewport pages in an AndroidX pager. Use its live WebViews, links and CSS,
 * never copy publisher HTML. Missing pager or a different page hierarchy keeps Readium's ordinary behaviour.
 */
internal class EpubScrollDocuments(publication: Publication) {
    private val boundaries = EpubChapterBoundaries(publication)
    private val measured = WeakHashMap<WebView, Measure>()
    private data class Measure(val width: Int, val height: Int, val content: Int, var pixels: Int = 0)
    var scale = 1.0

    fun refresh() = measured.clear()

    fun visibleWindow(pager: ViewPager, rtl: Boolean): Map<Int, EpubScrollDocument> {
        val count = pager.adapter?.count ?: 0
        if (pager.width < 1 || pager.height < 1) return emptyMap()
        val direction = if (rtl) -1 else 1
        return buildMap {
            for (page in pager.children) {
                val web = page.findReaderWebView() ?: continue
                val distance = (page.left - pager.scrollX).toDouble() / pager.width
                val index = pager.currentItem + direction * distance.roundToInt()
                if (index in 0 until count && web.width == pager.width && web.height > 0) {
                    val height = height(web)
                    val scale = web.resources.displayMetrics.density
                    val top = (boundaries.top(index) * scale).roundToInt()
                    val bottom = (boundaries.bottom(index) * scale).roundToInt()
                    if (height > 0) put(index, EpubScrollDocument(page, web, height, top, bottom))
                }
            }
        }
    }

    private fun height(web: WebView): Int {
        val old = measured[web]
        val unchanged = old?.width == web.width && old.height == web.height && old.content == web.contentHeight
        if (unchanged || web.contentHeight <= 0 || web.progress < Loaded) return old?.pixels ?: 0
        val measure = Measure(web.width, web.height, web.contentHeight)
        measured[web] = measure
        val script = epubScrollMeasureScript(scale)
        web.evaluateJavascript(EpubSameFileLinksScript, null)
        web.evaluateJavascript(script) { result ->
            if (measured[web] !== measure) return@evaluateJavascript
            val ratio = result?.toDoubleOrNull()?.takeIf { it.isFinite() && it > 0 } ?: return@evaluateJavascript
            measure.pixels = (web.height * ratio).roundToInt().coerceAtLeast(1)
            web.postInvalidateOnAnimation()
        }
        return old?.pixels ?: 0
    }

    companion object {
        const val WindowSize = 3
        private const val Loaded = 100
    }
}

/** scrollHeight has a one-screen floor. For shorter documents measure the actual flow instead. */
internal fun epubScrollMeasureScript(scale: Double): String = """
    ${buildEpubViewportPaddingScript(0, scale)}
    (function() {
      const body = document.body;
      if (!body || !innerHeight) return 0;
      const height = document.scrollingElement.scrollHeight;
      if (height > innerHeight) return height / innerHeight;
      const range = document.createRange();
      range.selectNodeContents(body);
      const end = range.getBoundingClientRect().bottom + scrollY;
      return Math.min(innerHeight, Math.max(end, 1)) / innerHeight;
    })();
""".trimIndent()
