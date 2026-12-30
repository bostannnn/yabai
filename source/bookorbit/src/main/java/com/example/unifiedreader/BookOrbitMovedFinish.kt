package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

private fun BookOrbitStoredSession.finishKey(id: String) = "orbit-moved-finish:$listOwner:$id"

// A file change can turn an explicit command into a page or a predicted last page into a
// bare percentage. Record the distinction before moving, scoped to this one edit.
internal suspend fun BookOrbitJournalStore.rememberFinish(
    owner: BookOrbitStoredSession, previous: ReaderProgressSnapshot, targetId: String,
) {
    if (!previous.isFinished) return
    val intent = if (explicitFinish(previous)) "mark" else "prediction"
    val setting = ListSettingEntity(owner.finishKey(targetId), "${previous.updatedAtEpochMillis}:$intent")
    write {
        queue?.checkCurrent(owner)
        database.listPreferenceDao().upsertSetting(setting)
    }
}

internal suspend fun BookOrbitJournalStore.explicitFinish(row: ReaderProgressSnapshot): Boolean {
    val owner = queue?.session
    if (owner == null || !row.isFinished) return row.markedRead
    val saved = withContext(Dispatchers.IO) { database.listPreferenceDao().settingValue(owner.finishKey(row.itemId)) }
    return when (saved) {
        "${row.updatedAtEpochMillis}:mark" -> true
        "${row.updatedAtEpochMillis}:prediction" -> false
        else -> row.markedRead
    }
}

// An old reader session can still describe the file that was replaced.
internal suspend fun BookOrbitJournalStore.positionWrite(
    item: ReadableItem, row: ReaderProgressSnapshot, cachedLength: Int?,
) = row.orbitWrite(item, if (explicitFinish(row)) null else cachedLength ?: item.pageCount)

internal fun BookOrbitReadStatus?.beatsMark(row: ReaderProgressSnapshot) =
    this?.source == "manual" && needsFinish() && newerThan(row.updatedAtEpochMillis)

internal suspend fun BookOrbitJournalStore.supersedesEdit(status: BookOrbitReadStatus?, row: ReaderProgressSnapshot): Boolean {
    val unread = status?.status == BookOrbitStatus.UNREAD.value && status.newerThan(row.updatedAtEpochMillis)
    return unread || (status.beatsMark(row) && explicitFinish(row))
}
