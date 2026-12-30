package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.ListPreferenceDao
import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private fun BookOrbitStoredSession.receiptKey(book: Long) = "orbit-status:$listOwner:$book"

private val BookOrbitStoredSession.intentPrefix get() = "orbit-transition:$listOwner:"
private fun BookOrbitStoredSession.intentKey(book: Long) = intentPrefix + book

internal fun ListPreferenceDao.pendingTransitions(session: BookOrbitStoredSession) =
    settingsWithPrefix(session.intentPrefix).map { it.key.substringAfterLast(':').toLong().localKey() }

internal fun ListPreferenceDao.beginTransition(session: BookOrbitStoredSession, book: Long, target: BookOrbitStatus) {
    upsertSetting(ListSettingEntity(session.intentKey(book), target.value))
}

// A lost PATCH response can be observed first by either uploader. Bind only the first
// matching observation to its exact stamp. A later reset must win normally.
internal fun ListPreferenceDao.resolveTransition(session: BookOrbitStoredSession, book: Long, status: BookOrbitReadStatus?) {
    val key = session.intentKey(book)
    val target = settingValue(key) ?: return
    if (deleteSettingIfCurrent(key, target) == 1 && status != null && target == status.status) {
        recordReceipt(session, book, status)
    }
}

internal fun ListPreferenceDao.recordReceipt(session: BookOrbitStoredSession, book: Long, status: BookOrbitReadStatus) {
    val stamp = status.updatedAt ?: return
    upsertSetting(ListSettingEntity(session.receiptKey(book), "${status.status}|$stamp"))
}

internal fun ListPreferenceDao.isReceipt(session: BookOrbitStoredSession, book: Long, status: BookOrbitReadStatus?) =
    status?.updatedAt != null && settingValue(session.receiptKey(book)) == "${status.status}|${status.updatedAt}"

// A list PATCH is not a reading reset. Keep the actual status but don't use its server
// timestamp to supersede a position, reset, start or completion from this device.
internal suspend fun BookOrbitJournalStore.forReading(
    book: Long, status: BookOrbitReadStatus?, resolve: Boolean = true,
): BookOrbitReadStatus? {
    val session = queue?.session
    if (session == null || status?.status == null) return status
    return withContext(Dispatchers.IO) {
        val settings = database.listPreferenceDao()
        if (resolve && settings.settingValue(session.intentKey(book)) != null) {
            database.runInTransaction(Runnable { settings.resolveTransition(session, book, status) })
        }
        if (settings.isReceipt(session, book, status)) status.copy(updatedAt = null) else status
    }
}
