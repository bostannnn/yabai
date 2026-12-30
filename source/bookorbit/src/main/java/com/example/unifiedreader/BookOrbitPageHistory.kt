package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.isComicReaderFormat
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitMediaApi
import com.example.unifiedreader.data.bookorbit.BookOrbitSession
import com.example.unifiedreader.journal.JournalReadingEvent
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private fun BookOrbitStoredSession.lengthKey(file: Long) = "orbit-pages:$listOwner:$file"

private fun Int?.positive() = this?.takeIf { it > 0 }

private fun bindingKey(id: String) = "orbit-history-file:$id"

internal fun BookOrbitJournalStore.bindArchive(id: String, key: String) {
    val settings = database.listPreferenceDao()
    if (settings.settingValue(bindingKey(id)) != key) settings.upsertSetting(ListSettingEntity(bindingKey(id), key))
}

internal class BookOrbitPageHistory(
    val item: ReadableItem,
    val counts: Map<Long, Int> = emptyMap(),
    private val sessions: Map<String, String> = emptyMap(),
    private val attempts: Map<Long?, Long?> = emptyMap(),
) {
    fun bindings(owner: BookOrbitStoredSession, events: List<JournalReadingEvent>): Map<String, String> {
        if (!item.format.isComicReaderFormat()) return sessions
        return sessions + events.associate { event ->
            val file = attempts.getOrDefault(event.attemptId(), item.fileId)
            event.id to (file?.let(owner::lengthKey) ?: "unknown")
        }
    }

    fun resolve(event: JournalReadingEvent): JournalReadingEvent {
        val attempt = event.attemptId()
        if (attempt !in attempts || !item.format.isComicReaderFormat()) return event
        val length = attempts[attempt]?.let(counts::get)
        return event.copy(pageCount = length, toPage = length.takeIf { event.toPercent == 1.0 })
    }
}

private fun JournalReadingEvent.attemptId() = remoteEventId?.removePrefix("attempt:")?.substringBefore(':')?.toLongOrNull()

internal suspend fun BookOrbitJournalStore.forHistory(
    history: BookOrbitScopedHistory,
    item: ReadableItem,
    sessions: List<BookOrbitSession>,
    media: BookOrbitMediaApi,
    active: Boolean,
): BookOrbitPageHistory {
    val owner = history.owner
    val primary = item.format.isComicReaderFormat()
    val comics = sessions.filter { it.fileFormat(item).isComicReaderFormat() }
    if (!primary && comics.isEmpty()) return BookOrbitPageHistory(item)
    val files = comics.mapNotNull { it.bookFileId }.toMutableSet()
    if (primary && (active || sessions.isNotEmpty())) files.add(item.fileId)
    val counts = files.mapNotNull { file ->
        archiveLength(history, file, media)?.let { file to it }
    }.toMap()
    val bindings = comics.associate { row ->
        "${item.id}:session:${row.id}" to (row.bookFileId?.let(owner::lengthKey) ?: "unknown")
    }
    val attempts = sessions.filter { it.attemptId != null }.groupBy { it.attemptId }
        .mapValues { (_, rows) -> rows.map { it.bookFileId }.distinct().singleOrNull() }
    val resolved = if (primary) item.copy(pageCount = counts[item.fileId]) else item
    return BookOrbitPageHistory(resolved, counts, bindings, attempts)
}

private suspend fun BookOrbitJournalStore.archiveLength(
    history: BookOrbitScopedHistory, file: Long, media: BookOrbitMediaApi,
): Int? {
    val owner = history.owner
    val key = owner.lengthKey(file)
    val cached = withContext(Dispatchers.IO) { database.listPreferenceDao().settingValue(key)?.toIntOrNull().positive() }
    val count = cached ?: runSuspendCatching { media.getPageCount(file) }
        .onFailure { if (history.perBook) throw it }.getOrNull().positive()
    if (cached == null && count != null) write {
        queue?.checkCurrent(owner)
        database.listPreferenceDao().upsertSetting(ListSettingEntity(key, count.toString()))
    }
    return count
}

internal suspend fun BookOrbitJournalStore.openedArchive(owner: BookOrbitStoredSession, item: ReadableItem, count: Int) {
    if (count <= 0) return
    write {
        if (queue?.session?.listOwner != owner.listOwner) return@write
        val settings = database.listPreferenceDao()
        val key = owner.lengthKey(item.fileId)
        settings.upsertSetting(ListSettingEntity(key, count.toString()))
        val clean = SyncState.CLEAN.name
        insertReadingSessions(getReadingSessionsForItem(item.id).filter {
            val binding = bindingKey("${item.id}:session:${it.remoteSessionId}")
            it.syncState == clean && it.pageCount != count && settings.settingValue(binding) == key
        }.map { it.copy(pageCount = count) })
        insertReadingEvents(getReadingEventsForItem(item.id).filter {
            it.syncState == clean && it.pageCount != count && settings.settingValue(bindingKey(it.id)) == key
        }.map { event ->
            val end = if (event.toPercent == 1.0 && event.toPage == event.pageCount) count else event.toPage
            event.copy(pageCount = count, toPage = end)
        })
    }
}
