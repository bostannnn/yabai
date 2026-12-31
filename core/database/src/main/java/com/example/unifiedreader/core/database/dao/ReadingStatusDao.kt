package com.example.unifiedreader.core.database.dao

import androidx.room.Dao
import androidx.room.Query
import androidx.room.Transaction
import androidx.room.Update
import com.example.unifiedreader.core.database.entity.LibraryGridRootEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.storedStatus
import com.example.unifiedreader.core.database.entity.withStatus
import com.example.unifiedreader.core.database.entity.withoutStatus
import com.example.unifiedreader.core.model.LibraryReadingStatus
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext

/** Update only the descriptor, including a standalone book's paged root. Series roots derive status from members. */
@Dao
abstract class ReadingStatusDao {
    data class Descriptor(val id: String, val remoteFileType: String?)

    @Query("SELECT id, remoteFileType FROM readable_items WHERE id IN (:ids) AND sourceType IN ('GRIMMORY', 'BOOKORBIT')")
    protected abstract fun descriptors(ids: List<String>): List<Descriptor>

    @Update(entity = ReadableItemEntity::class)
    protected abstract fun updateBooks(rows: List<Descriptor>)

    @Update(entity = LibraryGridRootEntity::class)
    protected abstract fun updateRoots(rows: List<Descriptor>)

    suspend fun setAside(ids: List<String>, status: LibraryReadingStatus?) =
        withContext(Dispatchers.IO) { writeSetAside(ids, status) }

    @Transaction
    protected open fun writeSetAside(ids: List<String>, status: LibraryReadingStatus?) {
        for (batch in ids.chunked(SQLITE_BIND_SAFE_CHUNK_SIZE)) {
            val changes = descriptors(batch).mapNotNull { row ->
                val old = row.remoteFileType.storedStatus()
                if (old == status) null else Descriptor(row.id, row.remoteFileType.withoutStatus(old).withStatus(status))
            }
            if (changes.isNotEmpty()) {
                updateBooks(changes)
                updateRoots(changes)
            }
        }
    }
}
