package com.example.unifiedreader

import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.sha256Hex
import java.util.UUID
import javax.inject.Inject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

internal const val LIST_BATCH_SIZE = 500

internal val orbitSource = SourceType.BOOKORBIT

internal val BookOrbitStoredSession.listOwner: String
    get() = "$pageCacheIdentity:${userId ?: accessToken.sha256Hex()}".sha256Hex()

internal fun BookOrbitStoredSession.selected(library: String) =
    !librarySync.needsChoice && library in librarySync.ids && (requestedLibraries?.contains(library) != false)

internal class OrbitListChange(
    val item: String,
    val library: String,
    val added: Boolean,
    val time: Long,
    val position: Int? = null,
)

internal data class OrbitListEdit(val row: ListSettingEntity) {
    val book = row.key.substringAfterLast(':').toLong()
    val itemId = book.localKey()
    val added = row.value.first() in "+~"
    val uncertain = row.value.first() in "?~!"
    val stillPresent = row.value.first() == '!'
    val time = row.value.substring(1).substringBefore('|').toLong()
    val position = row.value.split('|').getOrNull(3)?.toIntOrNull()
    val library = row.value.substringAfter('|').substringBefore('|')
}

/** One desired membership per owner, list and book. REPLACE puts new picks last, even in one batch.
 * A receipt can acknowledge only that edit, including when a later tap has the same millisecond. */
class BookOrbitListEdits @Inject constructor(
    internal val database: UnifiedReaderDatabase,
    internal val queue: BookOrbitQueue,
) {
    internal val settings get() = database.listPreferenceDao()
    private fun prefix(session: BookOrbitStoredSession, list: String?) =
        "orbit:${session.listOwner}:" + if (list == null) "" else "$list:"

    internal fun put(
        session: BookOrbitStoredSession, list: String, change: OrbitListChange,
    ): OrbitListEdit? {
        val book = change.item.substringAfterLast(':').toLongOrNull()
        if (book == null || change.item != orbitSource.remoteItemId(book.toString())) return null
        val sign = if (change.added) "+" else "-"
        val value = "$sign${change.time}|${change.library}|${UUID.randomUUID()}" + (change.position?.let { "|$it" } ?: "")
        val row = ListSettingEntity(prefix(session, list) + book, value)
        settings.upsertSetting(row)
        return OrbitListEdit(row)
    }

    internal fun pending(session: BookOrbitStoredSession, list: String? = null) =
        settings.settingsWithPrefix(prefix(session, list)).map(::OrbitListEdit)

    internal fun isCurrent(edit: OrbitListEdit) = settings.settingValue(edit.row.key) == edit.row.value

    // Change the receipt in the same transaction that checks the edit is still current.
    internal fun markUncertain(edit: OrbitListEdit): OrbitListEdit {
        val sign = if (edit.added) "~" else "?"
        val row = edit.row.copy(value = sign + edit.row.value.drop(1))
        settings.upsertSetting(row)
        return OrbitListEdit(row)
    }

    internal fun settle(edit: OrbitListEdit) = settings.deleteSettingIfCurrent(edit.row.key, edit.row.value) == 1

    internal fun selectedItems(session: BookOrbitStoredSession, ids: Collection<String>): Map<String, ReadableItem> =
        ids.distinct().chunked(LIST_BATCH_SIZE).flatMap { batch ->
            database.remoteCatalogDao().getLibraryItemsByIds(batch).mapNotNull { it.toDomainOrNull() }
        }.filter { it.sourceType == orbitSource && session.selected(it.libraryId) && it.remoteId?.toLongOrNull()?.localKey() == it.id }
            .associateBy { it.id }

    internal fun checkSelection(session: BookOrbitStoredSession) {
        queue.checkCurrent(session)
        val current = checkNotNull(queue.session)
        check(current.librarySync.ids == session.librarySync.ids &&
            (current.requestedLibraries ?: current.librarySync.ids) == (session.requestedLibraries ?: session.librarySync.ids))
    }

    internal suspend fun write(session: BookOrbitStoredSession, block: () -> Unit) = withContext(Dispatchers.IO) {
        database.runInTransaction(Runnable {
            checkSelection(session)
            block()
        })
    }
}
