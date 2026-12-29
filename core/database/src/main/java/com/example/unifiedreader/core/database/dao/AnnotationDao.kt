package com.example.unifiedreader.core.database.dao

import androidx.room.Dao
import androidx.room.Query
import androidx.room.Upsert
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import kotlinx.coroutines.flow.Flow

@Dao
interface AnnotationDao {
    @Query(
        """
        SELECT * FROM annotations
        WHERE itemId = :itemId AND deletedAtEpochMillis IS NULL
        ORDER BY progression, createdAtEpochMillis, id
        """,
    )
    fun observeForItem(itemId: String): Flow<List<AnnotationEntity>>

    @Query("SELECT * FROM annotations WHERE id = :id")
    fun findById(id: String): AnnotationEntity?

    @Upsert
    fun upsert(annotation: AnnotationEntity)

    @Query("DELETE FROM annotations WHERE id = :id")
    fun deleteById(id: String)

    @Query(
        """
        UPDATE annotations
        SET deletedAtEpochMillis = :deletedAtEpochMillis, updatedAtEpochMillis = :deletedAtEpochMillis
        WHERE id = :id
        """,
    )
    fun markDeleted(id: String, deletedAtEpochMillis: Long)
}
