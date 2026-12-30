package com.example.unifiedreader.core.database.entity

import androidx.room.Entity
import androidx.room.Index
import androidx.room.PrimaryKey

/** A reader's mark, keyed by a device-generated UUID and located by its Readium locator. */
@Entity(
    tableName = "annotations",
    indices = [
        Index(value = ["itemId"]),
        Index(value = ["sourceType", "syncState"]),
    ],
)
data class AnnotationEntity(
    @PrimaryKey val id: String,
    val itemId: String,
    val sourceType: String,
    val libraryId: String,
    val kind: String,
    val cfi: String?,
    val locatorJson: String,
    val text: String,
    val note: String?,
    val color: String,
    val style: String,
    val chapterTitle: String?,
    val progression: Double,
    val createdAtEpochMillis: Long,
    val updatedAtEpochMillis: Long,
    val remoteId: String?,
    val remoteUpdatedAtEpochMillis: Long?,
    val syncState: String?,
    val deletedAtEpochMillis: Long?,
    val owner: String? = null,
    val remoteColor: String? = null,
    val remoteFingerprint: String? = null,
    val resolvedFile: String? = null,
)
