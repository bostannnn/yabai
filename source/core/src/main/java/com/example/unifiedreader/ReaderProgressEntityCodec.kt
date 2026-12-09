package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.enumValueOrDefault

fun ReadingProgressEntity.toSnapshot(): ReaderProgressSnapshot = ReaderProgressSnapshot(
    itemId = itemId,
    locatorType = locatorType.enumValueOrDefault(LocatorType.PAGE),
    page = page,
    cfi = cfi,
    percent = percent,
    isFinished = isFinished,
    isExplicitUnreadReset = isExplicitUnreadReset,
    syncState = syncState.enumValueOrDefault(SyncState.CLEAN),
    updatedAtEpochMillis = updatedAtEpochMillis,
)

fun ReaderProgressSnapshot.toEntity(): ReadingProgressEntity = ReadingProgressEntity(
    itemId = itemId,
    locatorType = locatorType.name,
    page = page,
    cfi = cfi,
    percent = percent,
    isFinished = isFinished,
    isExplicitUnreadReset = isExplicitUnreadReset,
    syncState = syncState.name,
    updatedAtEpochMillis = updatedAtEpochMillis,
)
