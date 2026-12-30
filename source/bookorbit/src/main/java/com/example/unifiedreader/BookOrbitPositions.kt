package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadingProgress
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.progress.ProgressSyncLocator
import com.example.unifiedreader.core.model.progress.ProgressSyncSnapshot
import com.example.unifiedreader.core.model.progress.ProgressSyncStore
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitProgressWrite
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.pageIndexForFraction
import java.time.Instant
import kotlinx.serialization.SerializationException

internal fun ReaderProgressSnapshot.orbitWrite(item: ReadableItem, count: Int?): BookOrbitProgressWrite {
    val fraction = pagePercent(count) ?: percent ?: if (isFinished) 1.0 else 0.0
    return BookOrbitProgressWrite(
        fileId = item.fileId,
        percentage = fraction.coerceIn(0.0, 1.0) * PERCENT_SCALE,
        editedAt = Instant.ofEpochMilli(updatedAtEpochMillis).toString(),
        cfi = if (item.format == FormatType.EPUB) toRemoteEpubPosition()?.cfi else null,
        page = page?.takeIf { item.format != FormatType.EPUB && locatorType == LocatorType.PAGE }?.coerceAtLeast(0)?.plus(1),
    )
}

internal val BookOrbitReadingProgress.stamp: Long?
    get() = updatedAt.toServerEpochMillisOrNull() ?: textUpdatedAt.toServerEpochMillisOrNull()

// Compare the actual wire locators. A Readium JSON locator may have no EPUB CFI at all.
internal fun BookOrbitProgressWrite.matches(position: BookOrbitReadingProgress): Boolean {
    val stored = position.percentage ?: return false
    // PostgreSQL real rounds once to IEEE 754 binary32. Compare wire locators before clamping for display.
    return page == position.page && cfi == position.cfi && percentage.toFloat() == stored.toFloat()
}

private fun Int.localPage() = coerceAtLeast(1) - 1

internal fun ReaderProgressSnapshot.resolveOrbitPage(item: ReadableItem): ReaderProgressSnapshot {
    if (item.format == FormatType.EPUB || locatorType != LocatorType.PERCENT || isExplicitUnreadReset) return this
    val index = pageIndexForFraction(percent, item.pageCount)
    return if (index == null) this else copy(locatorType = LocatorType.PAGE, page = index)
}

internal fun BookOrbitReadingProgress.position(
    item: ReadableItem,
    finished: Boolean,
): ReaderProgressSnapshot {
    requireOrbit(fileId == null || item.fileId == fileId)
    val time = stamp ?: throw SerializationException("Undated BookOrbit position.")
    // A bare CFI lacks the resource href Readium needs. Keep it for a round trip and let
    // the reader use its progression fallback. Never put Readium's JSON on the wire.
    val fragment = cfi?.takeIf { item.format == FormatType.EPUB && it.startsWith("epubcfi(") && it.endsWith(')') }
    val index = page?.takeIf { item.format != FormatType.EPUB }?.localPage()
    requireOrbit(index != null || percentage != null)
    return ReaderProgressSnapshot(
        itemId = item.id,
        locatorType = when {
            index != null -> LocatorType.PAGE
            fragment != null -> LocatorType.CFI
            else -> LocatorType.PERCENT
        },
        page = index,
        cfi = fragment,
        percent = percentage?.div(PERCENT_SCALE)?.coerceIn(0.0, 1.0),
        isFinished = finished,
        updatedAtEpochMillis = time,
    ).resolveOrbitPage(item)
}

internal fun ProgressSyncStore.acceptOrbitPosition(
    item: ReadableItem,
    status: BookOrbitReadStatus?,
    position: BookOrbitReadingProgress?,
    cardFraction: Double? = null,
    echo: Long? = null,
) {
    val local = getProgress(item)
    val statusTime = status?.updatedAt.toServerEpochMillisOrNull()
    val remoteTime = position?.stamp
    if (status?.status == BookOrbitStatus.UNREAD.value && (remoteTime == null || remoteTime <= (statusTime ?: 0L))) {
        if (local.canClear(statusTime)) clearProgress(item.id)
        return
    }
    if (local?.syncState == SyncState.DIRTY && remoteTime != null && echo == remoteTime) return
    val read = status?.status == BookOrbitStatus.READ.value
    val precise = position?.takeIf { remoteTime != null }?.position(item, read)
    val next = choosePosition(item, local, precise, status, cardFraction ?: 1.0.takeIf { read })
    if (next != null) {
        saveProgress(
            item, ProgressSyncLocator(next.locatorType, next.page, next.cfi, next.percent),
            isFinished = next.isFinished, pageCount = item.pageCount, updatedAtEpochMillis = next.updatedAtEpochMillis,
        )
    }
}

private fun ProgressSyncSnapshot?.canClear(time: Long?) =
    this != null && syncState == SyncState.CLEAN && (time ?: Long.MIN_VALUE) > updatedAtEpochMillis

private fun choosePosition(
    item: ReadableItem,
    local: ProgressSyncSnapshot?,
    precise: ReaderProgressSnapshot?,
    status: BookOrbitReadStatus?,
    cardFraction: Double?,
): ReaderProgressSnapshot? {
    val read = status?.status == BookOrbitStatus.READ.value
    val statusTime = status?.updatedAt.toServerEpochMillisOrNull() ?: 0L
    val incoming = precise ?: cardFraction?.let {
        ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = it, isFinished = read, updatedAtEpochMillis = statusTime)
            .resolveOrbitPage(item)
    }
    return when {
        local == null -> incoming
        local.syncState == SyncState.LOCAL_ONLY -> null
        precise != null && precise.winsOver(local) -> precise
        local.syncState != SyncState.CLEAN -> null
        status != null && local.isFinished != read && statusTime >= local.updatedAtEpochMillis -> ReaderProgressSnapshot(
            item.id, local.locatorType, local.page, local.cfi, local.percent, read, updatedAtEpochMillis = local.updatedAtEpochMillis,
        )
        else -> null
    }
}

internal fun ReaderProgressSnapshot.winsOver(local: ProgressSyncSnapshot): Boolean =
    decideRemoteProgressSync(
        local, ReadingProgress(itemId, locatorType, page, cfi, percent, isFinished, updatedAtEpochMillis = updatedAtEpochMillis),
        nowEpochMillis = updatedAtEpochMillis,
    ) is RemoteProgressSyncDecision.ApplyRemote
