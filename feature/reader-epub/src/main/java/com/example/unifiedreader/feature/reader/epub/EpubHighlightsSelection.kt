package com.example.unifiedreader.feature.reader.epub

import android.webkit.WebView
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.HighlightPassage
import java.util.UUID
import kotlin.coroutines.resume
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.Job
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import org.json.JSONObject
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.publication.Locator
import org.readium.r2.shared.publication.Publication
import org.readium.r2.shared.util.AbsoluteUrl
import org.readium.r2.shared.util.Url

/** Capture the focused resource when the toolbar opens, before a menu tap can shift focus. */
internal class EpubHighlightsSelection(
    private val scope: CoroutineScope,
    private val publication: Publication,
    private val highlights: EpubHighlights,
    private val navigator: () -> EpubNavigatorFragment?,
    private val progress: () -> EpubBookProgress,
) {
    private var owner: WebView? = null
    private var selectionRead: Job? = null

    fun changed(active: Boolean) {
        owner = if (active) owner ?: navigator()?.view?.findFocus() as? WebView else null
    }

    fun dispose() {
        selectionRead?.cancel()
        owner = null
    }

    /** Only the first read belongs to the screen. The book owns the save as soon as we have a locator. */
    fun save(withNote: Boolean, finish: () -> Unit) {
        val web = owner
        val book = progress()
        val id = UUID.randomUUID()
        selectionRead = scope.launch(start = CoroutineStart.UNDISPATCHED) {
            val selection = captureOrFinish(web, id, book, finish)
            if (web != null && selection != null) {
                highlights.add(
                    selection.passage, withNote,
                    measure = {
                        try {
                            web.measureSelection(id, selection, book)
                        } finally {
                            finish()
                        }
                    },
                    onSaved = { web.clearSavedSelection(id) },
                )
            }
        }
    }

    private suspend fun captureOrFinish(
        web: WebView?,
        id: UUID,
        book: EpubBookProgress,
        finish: () -> Unit,
    ): CapturedHighlight? {
        var selection: CapturedHighlight? = null
        try {
            selection = runSuspendCatching {
                web?.readSelection(id, navigator()?.currentLocator?.value, publication, book)
            }.getOrNull()
        } finally {
            if (selection == null) {
                finish()
                highlights.reportError(HighlightFailed)
            }
        }
        return selection
    }
}

private fun WebView.clearSavedSelection(id: UUID) {
    // A detached WebView cannot invalidate an already committed save.
    if (isAttachedToWindow) runCatching { evaluateJavascript("$EpubHighlightClearScript('$id')", null) }
}

private suspend fun WebView.evaluate(script: String, id: UUID): String? = readHighlightScript {
    suspendCancellableCoroutine { continuation ->
        evaluateJavascript("$script('$id')") { result ->
            if (continuation.isActive) continuation.resume(result)
        }
    }
}

private suspend fun WebView.measureSelection(id: UUID, selection: CapturedHighlight, book: EpubBookProgress): HighlightPassage {
    val result = evaluate(EpubHighlightRangeScript, id)?.takeUnless { it == "null" }?.let(::JSONObject) ?: return selection.passage
    return selection.measured(
        book, result.optString("href").substringBefore('#'), result.optString("text"),
        result.optString("paths"), result.optDouble("share"),
    )
}

internal data class CapturedHighlight(
    val passage: HighlightPassage,
    val document: String,
    val index: Int,
    val ordinal: Int?,
) {
    fun measured(book: EpubBookProgress, href: String, text: String, paths: String?, share: Double): HighlightPassage {
        if (document != href || !sameHighlightText(passage.text, text)) return passage
        return passage.copy(
            cfi = epubHighlightCfi(ordinal, paths),
            progression = book.highlightProgression(index, share, passage.progression),
        )
    }
}

private suspend fun WebView.readSelection(
    id: UUID,
    viewport: Locator?,
    publication: Publication,
    book: EpubBookProgress,
): CapturedHighlight? {
    val raw = evaluate(EpubHighlightSelectionScript, id)?.takeUnless { it == "null" } ?: return null
    val result = JSONObject(raw)
    val document = result.getString("href").substringBefore('#')
    val text = Locator.Text.fromJSON(result.getJSONObject("text"))
    return text?.takeUnless { it.highlight.isNullOrBlank() }?.let {
        publication.capture(document, viewport, it, book)
    }
}

// Match Readium 3.1.2's WebViewServer base. Never borrow a debounced viewport from a different chapter.
private fun Publication.capture(
    document: String,
    viewport: Locator?,
    text: Locator.Text,
    book: EpubBookProgress,
): CapturedHighlight? {
    val base = baseUrl as? AbsoluteUrl ?: checkNotNull(Url("https://readium/publication/"))
    val location = Url(document) ?: return null
    val index = readingOrder.indexOfFirst { base.resolve(it.url()).removeFragment().isEquivalent(location) }
    val link = readingOrder.getOrNull(index)
    val source = viewport?.takeIf { base.resolve(it.href).removeFragment().isEquivalent(location) }
        ?: link?.let { locatorFromLink(it) }
    return source?.takeIf { link != null }?.let {
        val locator = it.copy(text = text)
        val ordinal = epubResourcePath(locator.href.toString())?.let(book.spineOrdinals::get)
        CapturedHighlight(locator.highlightPassage(book, index, readingOrder.size), document, index, ordinal)
    }
}

private fun Locator.highlightPassage(book: EpubBookProgress, index: Int, count: Int): HighlightPassage {
    val total = locations.totalProgression
        ?: withContinuousProgression(locations.progression ?: 0.0, index, book, count).locations.totalProgression
        ?: 0.0
    return HighlightPassage(
        locatorJson = toJSON().toString(),
        text = text.highlight.orEmpty(),
        progression = total,
        chapterTitle = book.tocEntries.currentEpubChapterTitle(total, href.removeFragment().toString()) ?: title,
    )
}
