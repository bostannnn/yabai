package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.annotations.MaxAnnotationCfiLength
import kotlinx.coroutines.withTimeoutOrNull

internal fun epubSpinePrefix(ordinal: Int?): String? =
    ordinal?.takeIf { it > 0 }?.let { "/6/${2L * it}!" }

internal fun epubHighlightCfi(ordinal: Int?, paths: String?): String? {
    val prefix = epubSpinePrefix(ordinal) ?: return null
    val cfi = "epubcfi($prefix$paths)"
    return cfi.takeIf { it.length <= MaxAnnotationCfiLength && RangePaths.matches(paths.orEmpty()) }
}

internal fun sameHighlightText(expected: String, measured: String): Boolean =
    expected.trim().replace(Whitespace, " ") == measured.trim().replace(Whitespace, " ")

private val Whitespace = Regex("""[\s\p{Z}]+""")

// Each path consists of even element steps. The endpoints end with an odd text step and a UTF-16 offset.
private const val Element = "/[0-9]*[02468]"
private const val Endpoint = "(?:$Element)*/[0-9]*[13579]:[0-9]+"
private val RangePaths = Regex("(?:$Element)+,$Endpoint,$Endpoint")
private const val CaptureTimeoutMillis = 400L

/** Both reads use cancellable WebView callbacks, including when a detached page never answers. */
internal suspend fun readHighlightScript(evaluate: suspend () -> String?): String? =
    withTimeoutOrNull(CaptureTimeoutMillis) { runSuspendCatching { evaluate() }.getOrNull() }

// Readium returns the quote and its before/after context. Keep an identity check on this exact
// DOM range so moving a handle or selecting the same words elsewhere invalidates the capture.
internal const val EpubHighlightSelectionScript = """
(function (id) {
    const current = window.readium.getCurrentSelection();
    const selection = window.getSelection();
    if (!current || !selection.rangeCount) return null;
    const range = selection.getRangeAt(0);
    const {startContainer, startOffset, endContainer, endOffset} = range;
    const href = location.href.split('#')[0];
    const words = text => text.trim().replace(/\s+/g, ' ');
    range.yabaiMatches = token => token === id && range.startContainer === startContainer &&
        range.startOffset === startOffset && range.endContainer === endContainer && range.endOffset === endOffset &&
        href === location.href.split('#')[0] && words(selection.toString()) === words(current.text.highlight);
    return {text: current.text, href: location.href};
})
"""

internal const val EpubHighlightClearScript = """
(function (id) {
    const selection = window.getSelection();
    if (!selection || !selection.rangeCount) return;
    const range = selection.getRangeAt(0);
    if (range.yabaiMatches && range.yabaiMatches(id)) selection.removeAllRanges();
})
"""

// EPUB CFI range: common element path, relative start, relative end. The root is <html>.
// Count only element siblings. Adjacent text across comments shares one odd step.
internal const val EpubHighlightRangeScript = """
(function (id) {
    const selection = window.getSelection();
    if (!selection || !selection.rangeCount || selection.isCollapsed) return null;
    const range = selection.getRangeAt(0);
    if (!range.yabaiMatches || !range.yabaiMatches(id)) return null;
    const before = document.createRange();
    before.selectNodeContents(document.body);
    before.setEnd(range.startContainer, range.startOffset);
    const length = document.body.textContent.length;
    const result = {text: selection.toString(), href: location.href,
        share: length ? Math.min(1, before.toString().length / length) : 0};
    function point(node, offset, start) {
        if (node.nodeType !== Node.TEXT_NODE) {
            const walker = document.createTreeWalker(node, NodeFilter.SHOW_TEXT);
            let edge = null;
            while (walker.nextNode()) {
                const child = walker.currentNode;
                if (child.length && range.intersectsNode(child)) {
                    edge = child;
                    if (start) break;
                }
            }
            if (!edge) return null;
            node = edge;
            offset = start ? 0 : edge.length;
        }
        let step = 1;
        for (let prev = node.previousSibling; prev; prev = prev.previousSibling) {
            if (prev.nodeType === Node.ELEMENT_NODE) break;
            if (prev.nodeType === Node.TEXT_NODE) offset += prev.length;
        }
        for (let prev = node.previousElementSibling; prev; prev = prev.previousElementSibling) step += 2;
        const path = [step + ':' + offset];
        for (let el = node.parentElement; el && el !== document.documentElement; el = el.parentElement) {
            let number = 2;
            for (let prev = el.previousElementSibling; prev; prev = prev.previousElementSibling) number += 2;
            path.unshift(number);
        }
        return path;
    }
    const a = point(range.startContainer, range.startOffset, true);
    const b = point(range.endContainer, range.endOffset, false);
    if (!a || !b) return result;
    let n = 0;
    while (n < a.length - 1 && a[n] === b[n]) n++;
    if (!n) return result;
    result.paths = '/' + a.slice(0, n).join('/') + ',/' + a.slice(n).join('/') + ',/' + b.slice(n).join('/');
    return result;
})
"""
