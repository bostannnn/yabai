package com.example.unifiedreader.feature.journal

/** The journal's panels, as its grid places them. */
internal enum class JournalSlot {
    WhenYouRead,
    ReadingDays,
    Ratings,
    Pages,
    TimeByMonth,
    WhatYouRead,
    Finished,
    MostRead,
    Lists,
}

/** A place in a row: [span] twelfths wide, its panels stacked one over the other. */
internal data class JournalCellLayout(val span: Int, val slots: List<JournalSlot>)

/**
 * The journal as rows on a twelve-column grid where [wide]: the reading time across the page, then one big
 * panel with up to two smaller ones stacked beside it. Below that every panel is a row of its own, in the
 * same order. Only the panels in [present] are placed: what is left in a row widens to fill it, and a row
 * with nothing in it goes.
 */
internal fun journalLayout(
    month: Boolean,
    wide: Boolean,
    present: Set<JournalSlot>,
): List<List<JournalCellLayout>> {
    fun cell(span: Int, vararg slots: JournalSlot) = JournalCellLayout(span, slots.toList())
    val plan = listOf(
        listOf(cell(12, JournalSlot.WhenYouRead)),
        listOf(cell(7, JournalSlot.ReadingDays), cell(5, JournalSlot.Ratings, JournalSlot.Pages)),
        listOf(cell(7, JournalSlot.WhatYouRead), cell(5, JournalSlot.Finished)),
        if (month) {
            listOf(cell(12, JournalSlot.MostRead))
        } else {
            listOf(cell(5, JournalSlot.TimeByMonth), cell(7, JournalSlot.MostRead))
        },
        listOf(cell(12, JournalSlot.Lists)),
    )
    return plan.flatMap { row ->
        val cells = row
            .map { cell -> cell.copy(slots = cell.slots.filter { slot -> slot in present }) }
            .filter { cell -> cell.slots.isNotEmpty() }
        when {
            cells.isEmpty() -> emptyList()
            !wide -> cells.flatMap { cell -> cell.slots.map { slot -> listOf(JournalCellLayout(12, listOf(slot))) } }
            else -> {
                val last = cells.last()
                listOf(cells.dropLast(1) + last.copy(span = last.span + 12 - cells.sumOf(JournalCellLayout::span)))
            }
        }
    }
}
