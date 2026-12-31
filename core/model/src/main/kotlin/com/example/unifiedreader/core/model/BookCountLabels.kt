package com.example.unifiedreader.core.model

/**
 * "1 book", "1200 books". Pass the screen's [formatNumber] for grouped digits, or null
 * for just the noun when the number is displayed separately.
 */
fun bookCountLabel(count: Int, formatNumber: ((Int) -> String)? = { it.toString() }): String {
    val noun = if (count == 1) "book" else "books"
    return if (formatNumber == null) noun else "${formatNumber(count)} $noun"
}
