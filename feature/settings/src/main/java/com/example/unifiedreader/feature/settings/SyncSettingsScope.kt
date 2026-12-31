package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.bookCountLabel

/** The hub stays source-wide even when the adjacent page belongs to just one server. */
internal fun SyncSettingsUiState.forSyncPage(page: SettingsPage): SyncSettingsUiState {
    if (page !is SettingsPage.SourceDetail) return this
    val groups = sourceGroups.filter { it.sourceType == page.sourceType }
    val extra = additional?.takeIf { it.source == page.sourceType }
    val changes = extra?.changes.orEmpty()
    val unconfirmed = changes.count { it.unconfirmed }
    val queued = groups.sumOf { it.queuedCount } + changes.size - unconfirmed
    val failed = groups.sumOf { it.failedCount } + unconfirmed
    return copy(
        pendingCount = queued + failed, queuedCount = queued, failedCount = failed,
        sourceGroups = groups, additional = extra,
        goneItems = goneItems.filter { it.belongsTo(page.sourceType) },
        waitingSinceLabel = waitingSinceLabel.takeIf { pendingCount == queued + failed },
        lastAttemptLabel = groups.singleOrNull()?.lastAttemptLabel?.removePrefix("Last attempt: "),
    )
}

/** Bind Keep to the same snapshot as the rows. BookOrbit resolves its own displayed revisions. */
fun SyncSettingsUiState.keepReadingAction(page: SettingsPage?, keep: (Set<String>) -> Unit): () -> Unit {
    val serverLink = page is SettingsPage.SourceDetail && page.topic == SourceTopic.SyncStatus
    if (page == null || (!serverLink && page != SettingsPage.SyncStatus)) return {}
    val ids = forSyncPage(page).goneItems.filter { it.isRemovedReading() }.mapTo(linkedSetOf()) { it.bookKey }
    return { if (ids.isNotEmpty()) keep(ids) }
}

internal fun List<SyncSettingsGoneItem>.keepLabel(): String {
    val books = distinctBy { it.bookKey }
    val servers = books.map { it.sourceLabel }.distinct().joinToString(" and ")
    val count = bookCountLabel(books.size)
    return "Keep on this device · $count from $servers"
}
