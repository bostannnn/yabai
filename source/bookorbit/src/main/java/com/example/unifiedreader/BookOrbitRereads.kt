package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

fun BookOrbitProgressSyncService.readAgain(item: ReadableItem, scope: CoroutineScope, notice: (String) -> Unit) {
    if (item.sourceType != sourceType) return
    scope.launch {
        runSuspendCatching { requestReread(item) }
            .onFailure { notice("Couldn’t save Read again. Try again.") }
            .onSuccess { if (!it) notice("Read again is waiting. Sync BookOrbit to try again.") }
    }
}

private val BookOrbitStoredSession.rereadPrefix get() = "orbit-reread:$listOwner:"

internal suspend fun BookOrbitJournalStore.requestAgain(owner: BookOrbitStoredSession, item: ReadableItem) {
    val tap = ListSettingEntity(owner.rereadPrefix + item.id, System.currentTimeMillis().toString())
    write {
        check(queue?.session?.listOwner == owner.listOwner)
        database.listPreferenceDao().upsertSetting(tap)
    }
}

internal suspend fun BookOrbitJournalStore.rereads() = withContext(Dispatchers.IO) {
    val prefix = queue?.session?.rereadPrefix ?: return@withContext emptyMap<String, ListSettingEntity>()
    database.listPreferenceDao().settingsWithPrefix(prefix).associateBy { it.key.removePrefix(prefix) }
}

// Called in the same transaction as the journal move.
internal fun BookOrbitJournalStore.moveReread(from: String, to: String) {
    val prefix = queue?.session?.rereadPrefix ?: return
    val settings = database.listPreferenceDao()
    val old = settings.settingValue(prefix + from) ?: return
    val current = settings.settingValue(prefix + to)?.toLongOrNull() ?: Long.MIN_VALUE
    if (old.toLong() > current) settings.upsertSetting(ListSettingEntity(prefix + to, old))
    settings.deleteSettingIfCurrent(prefix + from, old)
}

// The Library opens the existing place. Only Mark unread clears progress locally.
internal suspend fun BookOrbitJournalStore.sendReread(
    api: BookOrbitApi, item: ReadableItem, tap: ListSettingEntity, reset: Long?,
) {
    val requested = tap.value.toLong()
    if (reset == null || reset < requested) {
        val detail = api.catalog.getBook(item.bookId)
        requireOrbit(detail.id == item.bookId && detail.hasReadStatus)
        val status = detail.readStatus
        if (!status.newerThan(requested) && status?.status != BookOrbitStatus.REREADING.value) {
            api.sessions.startReread(item.bookId, resetProgress = false)
            requireOrbit(api.catalog.getBook(item.bookId).readStatus?.status == BookOrbitStatus.REREADING.value)
        }
    }
    write { database.listPreferenceDao().deleteSettingIfCurrent(tap.key, tap.value) }
}
