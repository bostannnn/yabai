package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

/** The sheet can only promise what the last catalog confirmed. The writer checks detail again. */
class BookOrbitWantedSources(
    private val credentials: BookOrbitCredentialStore,
    private val reader: ReaderSessionStore,
) {
    fun forItems(items: List<ReadableItem>, connected: Set<SourceType>): Set<SourceType> {
        val sources = items.map { it.sourceType }.toSet().intersect(connected)
        val owner = credentials.sessionFlow.value
        val ready = owner != null && !owner.readOnlyKey && !owner.queueHeld
        val accepted = ready && reader.isHydratedFlow.value && items.filter { it.sourceType == orbitSource }
            .all { checkNotNull(owner).accepts(it) }
        return if (accepted) sources else sources - orbitSource
    }

    private fun BookOrbitStoredSession.accepts(item: ReadableItem): Boolean {
        val id = item.remoteId?.toLongOrNull() ?: return false
        val eligible = selected(item.libraryId) && canUpload(item) && cardRevisions[id] == "${item.remoteFileId}:unread"
        val position = reader.progressByItemIdFlow.value[item.id]
        return eligible && (position == null || position.isExplicitUnreadReset)
    }
}
