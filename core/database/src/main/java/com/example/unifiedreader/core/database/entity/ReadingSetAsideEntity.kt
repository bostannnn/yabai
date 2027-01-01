package com.example.unifiedreader.core.database.entity

import androidx.room.Entity
import androidx.room.PrimaryKey

@Entity(tableName = "reading_set_aside")
data class ReadingSetAsideEntity(@PrimaryKey val itemId: String, val status: String)
