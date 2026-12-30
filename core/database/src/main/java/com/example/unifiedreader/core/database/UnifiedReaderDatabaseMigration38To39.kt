package com.example.unifiedreader.core.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

internal val MIGRATION_38_39 = object : Migration(38, 39) {
    override fun migrate(database: SupportSQLiteDatabase) {
        for (column in listOf("owner", "remoteColor", "remoteFingerprint", "resolvedFile")) {
            database.execSQL("ALTER TABLE annotations ADD COLUMN `$column` TEXT")
        }
    }
}
