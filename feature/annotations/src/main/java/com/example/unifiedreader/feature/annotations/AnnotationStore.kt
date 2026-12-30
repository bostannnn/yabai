package com.example.unifiedreader.feature.annotations

import com.example.unifiedreader.core.database.dao.AnnotationDao
import com.example.unifiedreader.core.database.entity.AnnotationEntity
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
) : AnnotationStore {
    // Read-modify-write edits must not overwrite each other or bring back a deleted mark.
    private val writes = Mutex()

    override fun observe(item: AnnotationItem): Flow<List<Annotation>> =
        dao.observeForItem(item.itemId).map { rows ->
            // The DAO orders by progression, creation time and id, like AnnotationOrder.
            rows.filter { it.kind == Highlight && it.sourceType == item.sourceType.name && it.libraryId == item.libraryId }
                .map { it.annotation(item) }
        }.distinctUntilChanged().flowOn(io)

    override suspend fun add(item: AnnotationItem, passage: HighlightPassage, color: AnnotationColor): Annotation =
        withContext(io) {
            val at = now()
            val entity = AnnotationEntity(
                id = UUID.randomUUID().toString(),
                itemId = item.itemId,
                sourceType = item.sourceType.name,
                libraryId = item.libraryId,
                kind = Highlight,
                cfi = passage.cfi?.takeIf { it.length <= MaxAnnotationCfiLength },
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
                syncState = null,
                deletedAtEpochMillis = null,
            )
            dao.upsert(entity)
            entity.annotation(item)
        }

    override suspend fun changeColor(id: String, color: AnnotationColor) = edit(id) { row ->
        dao.upsert(row.copy(color = color.value, updatedAtEpochMillis = now()))
    }

    override suspend fun changeNote(id: String, note: String?) = edit(id) { row ->
        dao.upsert(row.copy(note = note?.takeUnless(String::isBlank), updatedAtEpochMillis = now()))
    }

    override suspend fun delete(id: String): AnnotationUndo? {
        var undo: AnnotationUndo? = null
        edit(id) { row ->
            val deleted = if (row.remoteId == null) {
                dao.deleteById(id)
                null
            } else {
                val at = now()
                dao.markDeleted(id, at)
                row.copy(deletedAtEpochMillis = at, updatedAtEpochMillis = at)
            }
            undo = AnnotationUndo { restore(row, deleted) }
        }
        return undo
    }

    private suspend fun restore(row: AnnotationEntity, deleted: AnnotationEntity?) {
        writes.withLock {
            withContext(io) {
                if (dao.findById(row.id) == deleted) dao.upsert(row)
            }
        }
    }

    private suspend fun edit(id: String, action: (AnnotationEntity) -> Unit) {
        writes.withLock {
            withContext(io) {
                val row = dao.findById(id)
                if (row?.kind == Highlight && row.deletedAtEpochMillis == null) action(row)
            }
        }
    }
}

private fun AnnotationEntity.annotation(item: AnnotationItem) = Annotation(
    id = id,
    item = item,
    passage = HighlightPassage(locatorJson, text, progression, chapterTitle, cfi),
    color = AnnotationColor.fromValue(color),
    note = note,
    createdAtEpochMillis = createdAtEpochMillis,
    updatedAtEpochMillis = updatedAtEpochMillis,
)

private const val ChapterLimit = 500
private const val Highlight = "highlight"
