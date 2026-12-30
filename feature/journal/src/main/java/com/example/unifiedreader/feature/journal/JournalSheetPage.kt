package com.example.unifiedreader.feature.journal

/** What the journal's side sheet shows. Pages stack: Back returns to the one before, × closes. */
internal sealed interface JournalSheetPage {
    data class Day(val key: Int) : JournalSheetPage

    data class ReadingLog(val itemId: String) : JournalSheetPage

    data class Item(val itemId: String) : JournalSheetPage {
        fun requestRemoval(dismissThen: (() -> Unit) -> Unit, onRemoveItem: (String) -> Unit) {
            // Let disposal submit the draft before the user can confirm deletion.
            dismissThen { onRemoveItem(itemId) }
        }
    }

    /** The finished books carrying one name under Most read. */
    data class Name(val group: JournalMostReadGroup, val row: JournalFacetRow) : JournalSheetPage

    /** Every name of one kind, from its See all. */
    data class AllNames(val group: JournalMostReadGroup) : JournalSheetPage

    /** The period's finished books, or only the ones waiting for a rating. */
    data class Finished(val waitingOnly: Boolean) : JournalSheetPage
    data object Ratings : JournalSheetPage
    data object Stacks : JournalSheetPage
    data object ReadingTime : JournalSheetPage
}
