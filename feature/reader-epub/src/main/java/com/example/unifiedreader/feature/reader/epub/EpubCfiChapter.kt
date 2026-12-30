package com.example.unifiedreader.feature.reader.epub

import java.io.StringReader
import javax.xml.parsers.DocumentBuilderFactory
import org.w3c.dom.Element
import org.w3c.dom.Node
import org.xml.sax.InputSource

internal data class CfiQuote(val before: String, val highlight: String, val after: String, val share: Double)

private const val ContextLength = 128
private const val MaximumDepth = 256
private val UnstableText = setOf("script", "template", "noscript")
private val DocType = Regex("<!DOCTYPE[^>]*>", RegexOption.IGNORE_CASE)

// DOM textContent offsets, in UTF-16 code units. Index the chapter once for all its highlights.
internal class CfiChapter private constructor(html: Element) {
    private val text = StringBuilder()
    private var body: CfiNode? = null
    private val root = index(html, 0)

    fun resolve(range: CfiRange, expected: String): CfiQuote? = runCatching {
        val scope = checkNotNull(body)
        val start = boundary(range.start)
        val end = boundary(range.end)
        require(start >= scope.start && end <= scope.end && start < end)
        val words = text.substring(start, end)
        require(expected.isNotBlank() && sameHighlightText(expected, words))
        val before = text.substring(maxOf(start - ContextLength, scope.start), start)
        val after = text.substring(end, minOf(end + ContextLength, scope.end))
        val anchor = before + words + after
        require(text.indexOf(anchor, scope.start) == start - before.length)
        require(text.indexOf(anchor, start - before.length + 1) == -1)
        CfiQuote(before, words, after, (start - scope.start).toDouble() / (scope.end - scope.start))
    }.getOrNull()

    private fun boundary(point: CfiPoint): Int {
        var node = root
        for (step in point.steps.dropLast(1)) {
            node = node.element(step)
        }
        val step = point.steps.last()
        if (step.id != null) return node.element(step).boundary(point.offset)
        val last = step.index
        return when {
            last == 0 -> node.start
            last == (node.elements.size + 1) * 2 -> node.end
            last % 2 == 1 -> node.chunk(last / 2, point.offset ?: 0)
            else -> node.element(step).boundary(point.offset)
        }
    }

    private fun index(element: Element, depth: Int): CfiNode {
        require(depth < MaximumDepth)
        val node = CfiNode(text.length, element.getAttribute("id"))
        if (element.localName == "body") body = node
        require(element.localName !in UnstableText)
        var child = element.firstChild
        while (child != null) {
            when (child.nodeType) {
                Node.ELEMENT_NODE -> node.elements.add(index(child as Element, depth + 1))
                Node.TEXT_NODE, Node.CDATA_SECTION_NODE -> text.append(child.nodeValue)
            }
            node.childEnds.add(text.length)
            child = child.nextSibling
        }
        node.end = text.length
        return node
    }

    companion object {
        fun parse(source: String): CfiChapter? = runCatching {
            val xml = source.removePrefix("\uFEFF").replace(DocType, "").replace("&nbsp;", "&#160;")
            require("<!DOCTYPE" !in xml && "<!ENTITY" !in xml)
            // Readium looks up textContent but maps the result through SHOW_TEXT. CDATA
            // contributes only to the former. Dynamic body content also defeats static anchors.
            require("<![CDATA[" !in xml)
            val parser = DocumentBuilderFactory.newInstance().hardenedForBookPages().newDocumentBuilder()
            val root = parser.parse(InputSource(StringReader(xml))).documentElement
            require(root.localName == "html")
            CfiChapter(root)
        }.getOrNull()
    }
}

private class CfiNode(val start: Int, private val id: String) {
    val elements = mutableListOf<CfiNode>()
    val childEnds = mutableListOf<Int>()
    var end = start

    // Resolve assertions within the verified parent. Missing or ambiguous IDs invalidate the range.
    fun element(step: CfiStep): CfiNode {
        require(step.index % 2 == 0)
        return if (step.id == null) elements[step.index / 2 - 1] else elements.single { it.id == step.id }
    }

    // On an element Range.setStart/setEnd counts DOM children, including comments.
    fun boundary(offset: Int?) = if (offset == null || offset == 0) start else childEnds[offset - 1]

    // Text between two elements forms a single odd step, even across a comment.
    // Foliate resolves a virtual last chunk to the *start* of the last child.
    fun chunk(index: Int, offset: Int): Int {
        require(index <= elements.size)
        val left = elements.getOrNull(index - 1)?.end ?: start
        val right = elements.getOrNull(index)?.start ?: end
        require(offset in 0..(right - left))
        return when {
            left != right -> left + offset
            index == 0 -> start
            index == elements.size -> childEnds.getOrNull(childEnds.size - 2) ?: start
            else -> error("Missing CFI text chunk")
        }
    }
}
