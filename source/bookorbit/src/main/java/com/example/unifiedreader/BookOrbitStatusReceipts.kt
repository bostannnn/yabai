package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.ListPreferenceDao
import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private fun BookOrbitStoredSession.receiptKey(book: Long) = "orbit-status:$listOwner:$book"

internal fun ListPreferenceDao.recordReceipt(session: BookOrbitStoredSession, book: Long, status: BookOrbitReadStatus) {
    val stamp = status.updatedAt ?: return
    upsertSetting(ListSettingEntity(session.receiptKey(book), "${status.status}|$stamp"))
}

internal fun ListPreferenceDao.isReceipt(session: BookOrbitStoredSession, book: Long, status: BookOrbitReadStatus?) =
    status?.updatedAt != null && settingValue(session.receiptKey(book)) == "${status.status}|${status.updatedAt}"

// A list PATCH is not a reading reset. Keep the actual status but don't use its server
// timestamp to supersede a position, reset, start or completion from this device.
internal suspend fun BookOrbitJournalStore.forReading(book: Long, status: BookOrbitReadStatus?): BookOrbitReadStatus? {
    val session = queue?.session
    if (session == null || status?.updatedAt == null) return status
    val listStatus = status.status == BookOrbitStatus.UNREAD.value || status.status == BookOrbitStatus.WANT_TO_READ.value
    return if (!listStatus) status else withContext(Dispatchers.IO) {
        if (database.listPreferenceDao().isReceipt(session, book, status)) status.copy(updatedAt = null) else status
    }
}
