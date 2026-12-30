package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.database.dao.AnnotationDao
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import java.util.UUID
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext

fun interface AnnotationUndo {
    suspend fun restore()
}

interface AnnotationStore {
    val sync: AnnotationSync? get() = null
    fun bind(item: AnnotationItem): AnnotationItem =
        item.copy(owner = sync?.takeIf { it.source == item.sourceType }?.owner)

    suspend fun refresh(item: ReadableItem): Map<String, HighlightProjection> =
        sync?.takeIf { it.source == item.sourceType }?.refresh(item).orEmpty()

    suspend fun saveDraft(base: Annotation, value: String): Annotation {
        changeNote(base.id, value)
        return base.copy(note = value.takeUnless(String::isBlank))
    }
    suspend fun cache(placements: Map<Annotation, HighlightPassage>) = Unit
    /** Live highlights in book order. */
    fun observe(item: AnnotationItem): Flow<List<Annotation>>
    suspend fun add(item: AnnotationItem, passage: HighlightPassage, color: AnnotationColor): Annotation
    suspend fun changeColor(id: String, color: AnnotationColor)
    suspend fun changeNote(id: String, note: String?)
    suspend fun delete(id: String): AnnotationUndo?
}

class RoomAnnotationStore(
    private val dao: AnnotationDao,
    private val now: () -> Long = System::currentTimeMillis,
    private val io: CoroutineDispatcher = Dispatchers.IO,
    override val sync: AnnotationSync? = null,
    private val database: UnifiedReaderDatabase? = null,
) : AnnotationStore {
    // Read-modify-write edits must not overwrite each other or bring back a deleted mark.
    private val writes = Mutex()

    @OptIn(ExperimentalCoroutinesApi::class)
    override fun observe(item: AnnotationItem): Flow<List<Annotation>> {
        val source = sync?.takeIf { it.source == item.sourceType }
        return (source?.owners ?: flowOf(null)).distinctUntilChanged().flatMapLatest { owner ->
            val bound = item.owner == null || item.owner == owner
            if (!bound) flowOf(emptyList()) else dao.observeForItem(item.itemId, owner).map { rows ->
                rows.filter { it.belongsTo(item, source?.owner) }.map { it.annotation(item.copy(owner = it.owner)) }
            }
        }.distinctUntilChanged().flowOn(io)
    }

    override suspend fun cache(placements: Map<Annotation, HighlightPassage>) {
        transact {
            for ((mark, passage) in placements) {
                val row = dao.findById(mark.id, sync?.owner) ?: continue
                if (row.matchesPlacement(mark, passage)) {
                    dao.upsert(row.copy(
                        locatorJson = passage.locatorJson, progression = passage.progression, resolvedFile = passage.resolvedFile,
                    ))
                }
            }
        }
    }

    override suspend fun add(item: AnnotationItem, passage: HighlightPassage, color: AnnotationColor): Annotation =
        withContext(io) {
            val at = now()
            val owner = item.owner
            check(item == bind(item))
            check(item.sourceType != SourceType.BOOKORBIT || owner != null)
            val cfi = passage.cfi?.takeIf { it.isNotBlank() && it.length <= MaxAnnotationCfiLength }
            val entity = AnnotationEntity(
                id = UUID.randomUUID().toString(),
                itemId = item.itemId,
                sourceType = item.sourceType.name,
                libraryId = item.libraryId,
                kind = Highlight,
                cfi = cfi,
                locatorJson = passage.locatorJson,
                text = passage.text,
                note = null,
                color = color.value,
                style = Highlight,
                chapterTitle = passage.chapterTitle?.trim()?.take(ChapterLimit)?.ifEmpty { null },
                progression = passage.progression.coerceIn(0.0, 1.0),
                createdAtEpochMillis = at,
                updatedAtEpochMillis = at,
                remoteId = null,
                remoteUpdatedAtEpochMillis = null,
                owner = owner,
                remoteFingerprint = owner?.let { HighlightReceipt(file = item.fileId).encode() },
                resolvedFile = owner?.let { "" },
                syncState = owner?.let { if (cfi == null) SyncState.LOCAL_ONLY.name else SyncState.DIRTY.name },
                deletedAtEpochMillis = null,
            )
            transact {
                check(item == bind(item))
                dao.upsert(entity)
            }
            if (entity.canSync()) sync?.changed(item.itemId)
            entity.annotation(item)
        }

    override suspend fun changeColor(id: String, color: AnnotationColor) = edit(id) { row ->
        dao.upsert(row.edited(now()).copy(color = color.value, remoteColor = null))
    }

    override suspend fun changeNote(id: String, note: String?) = edit(id) { row ->
        dao.upsert(row.edited(now()).copy(note = note?.takeUnless(String::isBlank)))
    }

    override suspend fun saveDraft(base: Annotation, value: String): Annotation {
        var saved: Annotation? = null
        edit(base.id) { row ->
            check(row.owner == base.item.owner)
            val note = value.takeUnless(String::isBlank)
            val stale = row.owner != null && row.editorReceipt() != base.receipt && row.note != base.note
            val next = if (stale) combinedNote(row.note, note) else note
            val result = if (next == row.note) row else row.edited(now()).copy(note = next).also(dao::upsert)
            saved = result.annotation(base.item)
        }
        return checkNotNull(saved)
    }

    override suspend fun delete(id: String): AnnotationUndo? {
        var undo: AnnotationUndo? = null
        edit(id) { row ->
            val deleted = if (row.remoteId == null && row.syncState != HighlightState.Creating) {
                dao.deleteById(id, row.owner)
                null
            } else {
                val at = now()
                row.edited(at).copy(deletedAtEpochMillis = at).also(dao::upsert)
            }
            undo = AnnotationUndo { restore(row, deleted) }
        }
        return undo
    }

    private suspend fun restore(row: AnnotationEntity, deleted: AnnotationEntity?) {
        transact {
            if (row.ownedBy(sync?.owner)) {
                row.undo(dao.findById(row.id, row.owner), deleted)?.let(dao::upsert)
            }
        }
        if (row.canSync()) sync?.changed(row.itemId)
    }

    private suspend fun edit(id: String, action: (AnnotationEntity) -> Unit) {
        var changed: String? = null
        transact {
            val row = dao.findById(id, sync?.owner) ?: return@transact
            if (row.kind == Highlight && row.deletedAtEpochMillis == null && row.ownedBy(sync?.owner)) {
                action(row)
                if (row.canSync()) changed = row.itemId
            }
        }
        changed?.let { sync?.changed(it) }
    }

    private suspend fun transact(block: () -> Unit) {
        writes.withLock {
            withContext(io) {
                if (database == null) block() else database.runInTransaction(Runnable { block() })
            }
        }
    }
}

private fun AnnotationEntity.annotation(item: AnnotationItem) = Annotation(
    id = id,
    item = item,
    passage = HighlightPassage(
        locatorJson, text, progression, chapterTitle, cfi, resolvedFile,
        fileId = highlightReceipt.file, drawable = !highlightReceipt.unsafe,
    ),
    remoteId = remoteId,
    receipt = editorReceipt(),
    color = AnnotationColor.fromValue(color),
    note = note,
    createdAtEpochMillis = createdAtEpochMillis,
    updatedAtEpochMillis = updatedAtEpochMillis,
)

private fun AnnotationEntity.editorReceipt() = owner?.let {
    "$remoteId:$remoteUpdatedAtEpochMillis:${highlightReceipt.acknowledged}"
}

private fun AnnotationEntity.ownedBy(current: String?) =
    owner == null || (sourceType == SourceType.BOOKORBIT.name && owner == current)

private fun AnnotationEntity.canSync() = owner != null && syncState != SyncState.LOCAL_ONLY.name

private fun AnnotationEntity.belongsTo(item: AnnotationItem, current: String?) =
    kind == Highlight && sourceType == item.sourceType.name && libraryId == item.libraryId && ownedBy(current)

private fun AnnotationEntity.matchesPlacement(mark: Annotation, passage: HighlightPassage): Boolean {
    val owned = owner != null && owner == mark.item.owner && itemId == mark.item.itemId
    return owned && cfi == passage.cfi && text == passage.text && highlightReceipt.file == passage.fileId
}

private const val ChapterLimit = 500
private const val Highlight = "highlight"
