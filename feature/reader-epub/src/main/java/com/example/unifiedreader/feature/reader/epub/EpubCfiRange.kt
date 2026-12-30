package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.feature.annotations.MaxAnnotationCfiLength

internal data class CfiStep(val index: Int, val id: String?)
internal data class CfiPoint(val steps: List<CfiStep>, val offset: Int?)
internal data class CfiRange(val ordinal: Int, val start: CfiPoint, val end: CfiPoint)

internal fun parseCfiRange(cfi: String): CfiRange? = runCatching {
    require(cfi.length <= MaxAnnotationCfiLength && cfi.startsWith("epubcfi(") && cfi.endsWith(')'))
    CfiParser(cfi.substringAfter('(').dropLast(1)).range()
}.getOrNull()

// Consume assertions before looking for separators. A comma in an id or text assertion is not a range separator.
private class CfiParser(private val source: String) {
    private var cursor = 0

    fun range(): CfiRange {
        val spine = steps()
        require(spine.size == 2 && spine.first().index == SpineStep)
        val step = spine.last().index
        require(step > 0 && step % 2 == 0 && take('!'))
        val parent = steps()
        require(take(','))
        val start = endpoint(parent)
        require(take(','))
        val end = endpoint(parent)
        require(cursor == source.length)
        return CfiRange(step / 2, start, end)
    }

    private fun endpoint(parent: List<CfiStep>): CfiPoint {
        val path = parent + steps()
        require(path.isNotEmpty() && path.dropLast(1).all { it.index % 2 == 0 })
        val offset = if (take(':')) number() else null
        if (offset != null) assertion()
        return CfiPoint(path, offset)
    }

    private fun steps() = buildList {
        while (take('/')) add(CfiStep(number(), assertion()))
    }

    private fun assertion(): String? {
        if (!take('[')) return null
        val id = StringBuilder()
        var parameter = false
        while (!take(']')) {
            val char = source[cursor++]
            when {
                char == '^' -> {
                    val escaped = source[cursor++]
                    if (!parameter) id.append(escaped)
                }
                char == ';' || char == ',' -> parameter = true
                !parameter -> id.append(char)
            }
        }
        return id.toString().ifEmpty { null }
    }

    private fun number(): Int {
        val from = cursor
        while (source.getOrNull(cursor)?.isDigit() == true) cursor++
        return source.substring(from, cursor).toInt()
    }

    private fun take(token: Char): Boolean {
        val matched = source.getOrNull(cursor) == token
        if (matched) cursor++
        return matched
    }
}

private const val SpineStep = 6
