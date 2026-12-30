package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalSnapshot
import com.example.unifiedreader.journal.toItemRef

/** Only retain the books on this page. A removed book can still have a jacket in earlier reading history. */
internal fun SyncSettingsUiState.uploadBooks(catalog: List<ReadableItem>): Map<String, ReadableItem> {
    val wanted = goneItems.mapTo(hashSetOf()) { it.bookKey }
    sourceGroups.forEach { group -> group.items.mapNotNullTo(wanted) { it.itemId } }
    if (wanted.isEmpty()) return emptyMap()
    val books = catalog.asSequence().filter { it.id in wanted }.associateByTo(mutableMapOf()) { it.id }
    wanted.removeAll(books.keys)
    if (wanted.isNotEmpty()) journal?.fillMissing(wanted, books)
    return books
}

private fun JournalSnapshot.fillMissing(wanted: MutableSet<String>, books: MutableMap<String, ReadableItem>) {
    val refs = entries.asSequence().filter { it.itemId in wanted }.map { it.toItemRef() } +
        sessions.asSequence().filter { it.itemId in wanted }.map { it.toItemRef() } +
        events.asSequence().filter { it.itemId in wanted }.map { it.toItemRef() }
    for (ref in refs) {
        if (!ref.coverUrl.isNullOrBlank() || ref.itemId !in books) books[ref.itemId] = ref.asUploadBook()
        if (!ref.coverUrl.isNullOrBlank()) wanted.remove(ref.itemId)
        if (wanted.isEmpty()) break
    }
}

private fun JournalItemRef.asUploadBook() = ReadableItem(
    id = itemId, sourceType = sourceType, libraryId = libraryId,
    remoteId = itemId.substringAfter(":item:", "").takeIf { it.isNotBlank() },
    title = displayTitle, format = format, kind = itemKind, coverUrl = coverUrl,
)

/** One row of a source's queue: a book's waiting uploads of one kind, counted together. */
internal data class SyncQueueRow(
    val title: String,
    val line: String,
    val failed: Boolean,
    val itemId: String? = null,
)

/** "2 reading sessions · since 20 Oct", "Progress · since 20 Oct": a book's uploads of one kind on one row. */
internal fun SyncSettingsSourceGroup.queueRows(books: Map<String, ReadableItem> = emptyMap()): List<SyncQueueRow> =
    items.groupBy { item -> Triple(item.itemId ?: item.title, item.artifactLabel, item.stateLabel) }
        .map { (key, group) ->
            val (_, artifact, state) = key
            val first = group.first()
            val book = books[first.itemId]
            val author = book?.librarySecondaryText()?.takeIf { artifact == "Highlight" }
            val kind = if (group.size == 1) artifact else "${group.size} ${artifact.pluralArtifact()}"
            SyncQueueRow(
                title = book?.libraryPrimaryText() ?: first.title,
                line = listOfNotNull(author, kind, group.last().updatedAtLabel).joinToString(" · "),
                failed = state == "Failed",
                itemId = first.itemId,
            )
        }

/** "Grimmory · Progress, 2 reading sessions": a book no longer in the library, with what it held. */
internal fun SyncSettingsUiState.goneRows(books: Map<String, ReadableItem> = emptyMap()): List<SyncQueueRow> =
    goneItems.groupBy(SyncSettingsGoneItem::bookKey).values.map { book ->
        val kinds = book.groupBy(SyncSettingsGoneItem::artifactLabel).map { (artifact, items) ->
            if (items.size == 1) artifact else "${items.size} ${artifact.pluralArtifact()}"
        }
        SyncQueueRow(
            itemId = book.first().bookKey,
            title = books[book.first().bookKey]?.libraryPrimaryText() ?: book.first().title,
            line = "${book.first().sourceLabel} · ${kinds.joinToString(", ")}",
            failed = false,
        )
    }

private fun String.pluralArtifact(): String = when (this) {
    "Reading session" -> "reading sessions"
    "Reading status" -> "reading status updates"
    else -> "${lowercase()} updates"
}

private const val MaxVisibleSyncRowsPerSource = 6

internal fun List<SyncQueueRow>.visibleQueueRows(expanded: Boolean): List<SyncQueueRow> =
    if (expanded || size <= MaxVisibleSyncRowsPerSource) this else take(MaxVisibleSyncRowsPerSource)

/** Reading attempts use the same upload channel as Journal edits. Only independent receipts identify edited fields. */
fun journalUploadLabel(revision: Any?): String = when {
    revision is JournalReadingEvent -> "Reading status"
    revision is ItemJournalEntry && revision.sourceType.profile.independentJournalFields -> revision.fieldLabel()
    else -> UnknownJournalEdit
}

private const val UnknownJournalEdit = "Rating or review"

private fun ItemJournalEntry.fieldLabel(): String {
    // Older unlinked entries have no receipt. Neither a saved value nor an empty one proves an edit.
    val receipt = remoteEntryId ?: return UnknownJournalEdit
    val ratingPending = receipt.startsWith("pending:")
    val reviewPending = remoteReviewNoteId == null
    return when {
        ratingPending && reviewPending -> "Rating and review"
        ratingPending -> "Rating"
        reviewPending -> "Review"
        else -> UnknownJournalEdit
    }
}
