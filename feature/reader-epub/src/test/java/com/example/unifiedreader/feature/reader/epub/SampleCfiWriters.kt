package com.example.unifiedreader.feature.reader.epub

import javax.xml.parsers.DocumentBuilderFactory
import org.w3c.dom.Element
import org.w3c.dom.Node

/** The writers share only a DOM selection. Neither uses production parser steps or offsets. */
internal class SampleCfiWriters(source: String, id: String) {
    private val root = DocumentBuilderFactory.newInstance().newDocumentBuilder()
        .parse(source.byteInputStream()).documentElement
    private val paragraph = root.getElementsByTagName("p").let { nodes ->
        (0 until nodes.length).map { nodes.item(it) as Element }.single { it.getAttribute("id") == id }
    }
    private val leaves = paragraph.textNodes()

    private fun Node.textNodes(): List<Node> = when (nodeType) {
        Node.TEXT_NODE -> listOf(this)
        else -> (0 until childNodes.length).flatMap { childNodes.item(it).textNodes() }
    }

    private fun selection(index: Int, end: Boolean): Pair<Node, Int> {
        var offset = index
        for (leaf in leaves) {
            val length = leaf.nodeValue.length
            if (offset < length || end && offset == length) return leaf to offset
            offset -= length
        }
        error("Sample selection outside paragraph")
    }

    // EpubHighlightRangeScript.point: count previous elements, merge text back to the last element.
    private fun point(edge: Pair<Node, Int>): List<String> {
        val (text, offset) = edge
        fun previous(node: Node) = generateSequence(node.previousSibling) { it.previousSibling }
        fun count(node: Node) = previous(node).count { it is Element }
        val prior = previous(text).takeWhile { it !is Element }.filter { it.nodeType == Node.TEXT_NODE }
        val step = "${1 + 2 * count(text)}:${offset + prior.sumOf { it.nodeValue.length }}"
        val ancestors = generateSequence(text.parentNode) { it.parentNode }.takeWhile { it !== root }
        return ancestors.map { (2 + 2 * count(it)).toString() }.toList().asReversed() + step
    }

    fun capture(start: Int, end: Int): String {
        val a = point(selection(start, false))
        val b = point(selection(end, true))
        var n = 0
        while (n < a.lastIndex && a[n] == b[n]) n++
        val paths = listOf(a.take(n), a.drop(n), b.drop(n)).joinToString(",") { it.joinToString("/", prefix = "/") }
        return checkNotNull(epubHighlightCfi(7, paths))
    }

    private data class Part(val index: Int, val id: String?, val offset: Int?) {
        fun serialize() = buildString {
            append("/$index")
            if (!id.isNullOrEmpty()) {
                append('[')
                for (ch in id) {
                    if (ch in "^[](),;=") append('^')
                    append(ch)
                }
                append(']')
            }
            if (index % 2 == 1 && offset != null) append(":$offset")
        }
    }

    // Foliate indexChildNodes, including empty chunks. Slot zero is the virtual before element.
    private fun indexed(parent: Node): List<List<Node>> {
        val slots = mutableListOf(mutableListOf<Node>(), mutableListOf<Node>())
        for (i in 0 until parent.childNodes.length) {
            val node = parent.childNodes.item(i)
            when (node.nodeType) {
                Node.ELEMENT_NODE -> {
                    slots.add(mutableListOf(node))
                    slots.add(mutableListOf())
                }
                Node.TEXT_NODE, Node.CDATA_SECTION_NODE -> slots.last().add(node)
            }
        }
        return slots
    }

    private fun nodeToParts(node: Node, offset: Int?): List<Part> {
        val parent = node.parentNode
        val slots = indexed(parent)
        val index = slots.indexOfFirst { node in it }
        val shift = slots[index].takeWhile { it !== node }.sumOf { it.nodeValue.length }
        val part = Part(index, (node as? Element)?.getAttribute("id"), offset?.plus(shift))
        return if (parent === root) listOf(part) else nodeToParts(parent, null) + part
    }

    fun foliate(start: Int, end: Int): String {
        val a = selection(start, false).let { nodeToParts(it.first, it.second) }
        val b = selection(end, true).let { nodeToParts(it.first, it.second) }
        // buildRange moves equal steps into the parent until either offset is nonzero.
        val n = a.zip(b).takeWhile { (x, y) ->
            x.index == y.index && (x.offset ?: 0) == 0 && (y.offset ?: 0) == 0
        }.size
        fun path(parts: List<Part>) = parts.joinToString("") { it.serialize() }
        return "epubcfi(/6/14[spine]!${path(a.take(n))},${path(a.drop(n))},${path(b.drop(n))})"
    }
}
