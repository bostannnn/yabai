package com.example.unifiedreader

// Only catalogue rows and completed, durable reconciliations reach this checkpoint.
// Keep explicit retry IDs: a promotion or history-only change may leave both pages.
internal fun OrbitCardIndex.afterPull(pages: OrbitLightPages, finished: Set<Long>, success: Boolean): OrbitCardIndex {
    val changed = pages.changed.associateBy { it.item.bookId }
    val retry = (deferred + changed.keys + pages.historyOnly) - finished
    val done = changed.filterKeys { it in finished }
    val history = if (success) emptySet() else {
        handledHistory.intersect(pages.marks.historyIds) + pages.newHistory.filterValues { it in finished }.keys
    }
    val nextRevisions = if (done.isEmpty()) revisions else revisions + done.mapValues { it.value.revision() }
    val hashes = if (done.isEmpty() && retry.isEmpty()) fingerprints else {
        (fingerprints - retry) + done.mapValues { it.value.fingerprint() }
    }
    return copy(
        revisions = nextRevisions, fingerprints = hashes, order = pages.order, deferred = retry, handledHistory = history,
    )
}
