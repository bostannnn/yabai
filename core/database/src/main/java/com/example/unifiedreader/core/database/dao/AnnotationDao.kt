package com.example.unifiedreader.core.database.dao

import androidx.room.Dao
import androidx.room.Query
import androidx.room.Upsert
import com.example.unifiedreader.core.database.entity.AnnotationEntity
import kotlinx.coroutines.flow.Flow

private const val VISIBLE = "((sourceType = 'BOOKORBIT' AND owner = :owner) OR " +
    "(owner IS NULL AND (sourceType != 'BOOKORBIT' OR kind = 'highlight')))"

@Dao
interface AnnotationDao {
    @Query(
        """
        SELECT * FROM annotations
        WHERE itemId = :itemId AND deletedAtEpochMillis IS NULL AND
        """ + VISIBLE + """
        ORDER BY progression, createdAtEpochMillis, id
        """,
    )
    fun observeForItem(itemId: String, owner: String? = null): Flow<List<AnnotationEntity>>

    @Query("SELECT * FROM annotations WHERE id = :id AND " + VISIBLE)
    fun findById(id: String, owner: String? = null): AnnotationEntity?

    @Query(
        """SELECT * FROM annotations WHERE sourceType = :sourceType AND kind = 'highlight'
        AND owner = :owner AND (:itemId IS NULL OR itemId = :itemId)""",
    )
    fun forOwner(sourceType: String, owner: String, itemId: String? = null): List<AnnotationEntity>

    @Query(
        """SELECT * FROM annotations WHERE sourceType = :sourceType AND kind = 'highlight'
        AND owner = :owner AND (syncState IS NULL OR syncState NOT IN ('CLEAN', 'LOCAL_ONLY'))""",
    )
    fun waiting(sourceType: String, owner: String): Flow<List<AnnotationEntity>>

    @Query(
        """UPDATE annotations SET itemId = :target, libraryId = :library,
        remoteFingerprint = CASE WHEN remoteId IS NOT NULL AND remoteFingerprint NOT LIKE 'moved:%'
            THEN 'moved:' || remoteFingerprint ELSE remoteFingerprint END,
        resolvedFile = CASE WHEN cfi IS NOT NULL THEN '' ELSE resolvedFile END
        WHERE sourceType = 'BOOKORBIT' AND itemId = :old AND owner = :owner AND kind = 'highlight'""",
    )
    fun moveItem(old: String, target: String, library: String, owner: String)

    @Upsert
    fun upsert(annotation: AnnotationEntity)

    @Query("DELETE FROM annotations WHERE id = :id AND " + VISIBLE)
    fun deleteById(id: String, owner: String? = null)

    @Query(
        """
        UPDATE annotations
        SET deletedAtEpochMillis = :deletedAtEpochMillis, updatedAtEpochMillis = :deletedAtEpochMillis
        WHERE id = :id AND """ + VISIBLE,
    )
    fun markDeleted(id: String, deletedAtEpochMillis: Long, owner: String? = null)
}
