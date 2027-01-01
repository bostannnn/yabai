package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.statusFor
import com.example.unifiedreader.core.database.dao.ReadingStatusDao
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryProgressUpdate
import com.example.unifiedreader.data.grimmory.grimmorySetAside
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore

internal suspend fun pushDirtyGrimmoryProgress(
    api: GrimmoryApi,
    initial: GrimmorySyncTokens,
    items: List<ReadableItem>,
    readerSessionStore: ReaderSessionStore,
    statuses: ReadingStatusDao? = null,
): GrimmoryTokenRefreshResult<List<Throwable>> {
    val tokens = RefreshingTokens(initial.accessToken, initial.refreshToken, api.tokenRenewal)
    val itemsById = items.associateBy(ReadableItem::id)
    // The store samples the confirmed status on its IO save job, before this batch takes its snapshot.
    readerSessionStore.flushPendingWrites()
    val failures = pushDirtyProgress(readerSessionStore) { progress ->
        val item = itemsById[progress.itemId] ?: return@pushDirtyProgress ProgressPushPlan.Leave
        val remoteItemId = item.remoteId ?: return@pushDirtyProgress ProgressPushPlan.Leave
        val update = if (progress.isExplicitUnreadReset) {
            null
        } else {
            progress.toGrimmoryProgressUpdate(
                item = item,
                pageCount = readerSessionStore.getSession(item)?.pageCount ?: item.pageCount,
            ) ?: return@pushDirtyProgress ProgressPushPlan.Leave
        }
        ProgressPushPlan.Push(
            push = { isCurrent ->
                tokens.run { token ->
                    val before = statuses?.statusFor(item.id)
                    val entry = api.getBookEntry(accessToken = token, bookId = remoteItemId)
                    val held = statuses.observeGrimmoryStatus(item, entry?.readStatus, before)
                    val serverCopy = progress.newerServerCopy(remote = entry?.progress)
                    if (serverCopy != null) return@run PendingProgressPush.ServerNewer(serverCopy)
                    if (!isCurrent()) return@run PendingProgressPush.Skipped
                    if (update == null) {
                        api.resetBookProgress(accessToken = token, bookId = remoteItemId)
                    } else {
                        api.updateProgress(accessToken = token, progress = update)
                    }
                    if (held != null && held == progress.setAsideAtSave && update?.isFinished == false) {
                        api.resumeAfterSave(token, item, update, statuses)
                    }
                    PendingProgressPush.Pushed
                }
            },
        )
    }
    return tokens.result(failures)
}

private suspend fun ReadingStatusDao?.observeGrimmoryStatus(
    item: ReadableItem, status: String?, before: LibraryReadingStatus?,
): LibraryReadingStatus? {
    val held = status.grimmorySetAside()
    if (held != null || (before != null && status != null)) this?.setAside(listOf(item.id), held)
    return held
}

// A failed resume must not retry the already accepted position.
private suspend fun GrimmoryApi.resumeAfterSave(
    token: String,
    item: ReadableItem,
    update: GrimmoryProgressUpdate,
    statuses: ReadingStatusDao?,
) {
    runSuspendCatching {
        updateBookStatus(token, listOf(update.bookId.toLong()), "READING")
        statuses?.setAside(listOf(item.id), null)
    }
}

internal fun ReaderProgressSnapshot.toReaderLocator(): ReaderLocator = ReaderLocator(
    locatorType = locatorType,
    page = page,
    cfi = cfi,
    percent = percent,
)

internal fun ReaderProgressSnapshot.toGrimmoryProgressUpdate(
    item: ReadableItem,
    pageCount: Int? = item.pageCount,
): GrimmoryProgressUpdate? {
    val remoteItemId = item.remoteId ?: return null
    val epubPosition = if (item.format == FormatType.EPUB) {
        toRemoteEpubPosition() ?: percent?.let { RemoteEpubPosition() } ?: return null
    } else {
        null
    }
    val positionData = if (epubPosition != null) {
        epubPosition.cfi
    } else {
        when (locatorType) {
            LocatorType.CFI -> cfi
            LocatorType.PAGE -> page?.let { (it + 1).coerceAtLeast(1).toString() }
            LocatorType.PERCENT -> percent?.let { (it.coerceIn(0.0, 1.0) * 100.0).toInt().toString() }
        } ?: return null
    }
    return GrimmoryProgressUpdate(
        bookId = remoteItemId,
        bookFileId = item.remoteFileId,
        bookType = item.remoteFileType ?: item.format.name,
        positionData = positionData,
        positionHref = epubPosition?.href,
        percent = percent ?: pagePercent(pageCount) ?: 0.0,
        contentSourceProgressPercent = epubPosition?.chapterProgressPercent,
        isFinished = isFinished,
        updatedAtEpochMillis = updatedAtEpochMillis,
    )
}
