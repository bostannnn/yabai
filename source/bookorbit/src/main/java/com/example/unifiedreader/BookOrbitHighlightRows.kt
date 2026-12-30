package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.core.model.toServerEpochMillisOrNull
import com.example.unifiedreader.data.bookorbit.BookOrbitAnnotation
import com.example.unifiedreader.feature.annotations.HighlightReceipt
import com.example.unifiedreader.feature.annotations.highlightReceipt
import java.util.UUID

internal val AnnotationEntity.waitingHighlight: Boolean
    get() = syncState != SyncState.CLEAN.name && syncState != SyncState.LOCAL_ONLY.name

internal fun BookOrbitAnnotation.sameRange(row: AnnotationEntity) =
    bookFileId?.toString()?.let { it == row.highlightReceipt.file && cfi == row.cfi && text == row.text } == true

internal fun AnnotationEntity.availability(unavailable: Boolean): AnnotationEntity =
    copy(remoteFingerprint = highlightReceipt.copy(unavailable = unavailable).encode())

internal fun AnnotationEntity.movedTo(item: ReadableItem): AnnotationEntity = copy(
    itemId = item.id, libraryId = item.libraryId, resolvedFile = "", locatorJson = "",
    remoteFingerprint = highlightReceipt.copy(moved = true).encode(),
)

// The hub omits updatedAt. Retain the last observed contents across offline edits, including style.
internal fun BookOrbitAnnotation.fingerprint() = listOf(bookFileId?.toString(), cfi, text, note, color?.normalizedColor(), style)
    .joinToString { "${it?.length}:$it" }.sha256Hex()

internal val BookOrbitAnnotation.version: Long?
    get() = updatedAt.toServerEpochMillisOrNull().also { requireOrbit(updatedAt == null || it != null) }

private const val HUB_ONLY = "hub:"

internal fun BookOrbitAnnotation.sameContents(row: AnnotationEntity) =
    row.highlightReceipt.acknowledged?.removePrefix(HUB_ONLY) == fingerprint()

internal fun BookOrbitAnnotation.changedSince(row: AnnotationEntity): Boolean {
    val receipt = row.highlightReceipt
    if (receipt.attempted == fingerprint()) return false
    val knownTime = receipt.acknowledged?.startsWith(HUB_ONLY) == false && !receipt.moved
    return !sameContents(row) || knownTime && row.remoteUpdatedAtEpochMillis != version
}

internal fun BookOrbitAnnotation.asHighlight(
    item: ReadableItem, owner: String, old: AnnotationEntity?, hub: Boolean = false,
): AnnotationEntity {
    val stamp = checkNotNull(highlightedAt.toServerEpochMillisOrNull() ?: createdAt.toServerEpochMillisOrNull())
    val hex = color.orEmpty().normalizedColor()
    val previous = old?.takeIf { drawable() && sameRange(it) }
    val fingerprint = fingerprint()
    val prior = previous?.highlightReceipt
    val same = hub && prior?.takeUnless { it.moved }?.acknowledged == fingerprint
    val time = if (same) previous?.remoteUpdatedAtEpochMillis else version
    val receipt = if (hub && !same && time == null) HUB_ONLY + fingerprint else fingerprint
    return AnnotationEntity(
        id = old?.id ?: UUID.randomUUID().toString(), owner = owner,
        sourceType = orbitSource.name, itemId = item.id, libraryId = item.libraryId,
        kind = "highlight", style = style ?: "highlight", note = note,
        cfi = cfi, text = text.orEmpty(), chapterTitle = chapterTitle,
        remoteColor = hex, color = highlightColor(hex),
        locatorJson = previous?.locatorJson.orEmpty(), progression = previous?.progression ?: 0.0,
        resolvedFile = if (previous != null) previous.resolvedFile else "",
        createdAtEpochMillis = stamp, updatedAtEpochMillis = time ?: stamp,
        remoteId = checkNotNull(id).toString(), remoteUpdatedAtEpochMillis = time,
        remoteFingerprint = HighlightReceipt(bookFileId?.toString(), receipt, unsafe = !drawable()).encode(),
        syncState = SyncState.CLEAN.name, deletedAtEpochMillis = null,
    )
}

internal fun BookOrbitAnnotation.epubMark(): Boolean {
    val epub = page == null && !cfi.isNullOrBlank()
    if (epub) {
        requireOrbit(highlightedAt.toServerEpochMillisOrNull() != null || createdAt.toServerEpochMillisOrNull() != null)
    }
    return epub
}

internal fun BookOrbitAnnotation.drawable() =
    !text.isNullOrBlank() && !color.isNullOrBlank() && positionStatus != "failed"
