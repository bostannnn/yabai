package com.example.unifiedreader.core.database.dao

import androidx.room.Dao
import androidx.room.Insert
import androidx.room.OnConflictStrategy
import androidx.room.Query
import androidx.room.Transaction
import com.example.unifiedreader.core.database.entity.ReadingSetAsideEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.withContext

@Dao
abstract class ReadingStatusDao {
    data class Existing(val id: String, val status: String?)

    // Room emits on every invalidation, even when the answer stays true. The collector reads
    // the rows once, in the same short transaction as the catalog revision.
    @Query("SELECT EXISTS(SELECT 1 FROM reading_set_aside)")
    abstract fun observeChanges(): Flow<Boolean>

    @Query("SELECT * FROM reading_set_aside")
    protected abstract fun rows(): List<ReadingSetAsideEntity>

    fun current(): Map<String, LibraryReadingStatus> = rows().associate { it.itemId to LibraryReadingStatus.valueOf(it.status) }

    @Query("SELECT * FROM reading_set_aside WHERE itemId IN (:ids)")
    protected abstract fun byIds(ids: List<String>): List<ReadingSetAsideEntity>

    @Transaction
    open fun forItems(ids: List<String>): Map<String, LibraryReadingStatus> =
        ids.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE).flatMap(::byIds).associate { it.itemId to LibraryReadingStatus.valueOf(it.status) }

    @Query(
        """SELECT b.id, s.status FROM readable_items b LEFT JOIN reading_set_aside s ON s.itemId = b.id
           WHERE b.id IN (:ids) AND b.sourceType IN ('GRIMMORY','BOOKORBIT')""",
    )
    protected abstract fun existing(ids: List<String>): List<Existing>

    @Insert(onConflict = OnConflictStrategy.REPLACE)
    protected abstract fun upsert(rows: List<ReadingSetAsideEntity>)

    @Query("DELETE FROM reading_set_aside WHERE itemId IN (:ids)")
    protected abstract fun delete(ids: List<String>)

    suspend fun setAside(ids: List<String>, status: LibraryReadingStatus?) =
        withContext(Dispatchers.IO) { applyChanges(CatalogStatuses(ids.associateWith { status })) }

    @Transaction
    open fun applyChanges(changes: CatalogStatuses) {
        for (ids in changes.updates.keys.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE)) {
            val removed = mutableListOf<String>()
            val changed = mutableListOf<ReadingSetAsideEntity>()
            for ((id, previous) in existing(ids)) {
                val status = changes.updates[id]
                if (previous == status?.name) continue
                if (status == null) removed += id else {
                    require(status == LibraryReadingStatus.ON_HOLD || status == LibraryReadingStatus.DROPPED)
                    changed += ReadingSetAsideEntity(id, status.name)
                }
            }
            if (removed.isNotEmpty()) delete(removed)
            if (changed.isNotEmpty()) upsert(changed)
        }
    }
}

suspend fun ReadingStatusDao.statusFor(id: String): LibraryReadingStatus? =
    withContext(Dispatchers.IO) { forItems(listOf(id))[id] }
