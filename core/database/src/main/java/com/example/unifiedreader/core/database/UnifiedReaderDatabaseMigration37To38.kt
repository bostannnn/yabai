package com.example.unifiedreader.core.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

/** Stores highlights and other marks readers make in their books on this device. */
internal val MIGRATION_37_38 = object : Migration(37, 38) {
    override fun migrate(database: SupportSQLiteDatabase) {
        database.execSQL(
            "CREATE TABLE IF NOT EXISTS `annotations` (" +
                "`id` TEXT NOT NULL, `itemId` TEXT NOT NULL, `sourceType` TEXT NOT NULL, `libraryId` TEXT NOT NULL, " +
                "`kind` TEXT NOT NULL, `cfi` TEXT, `locatorJson` TEXT NOT NULL, `text` TEXT NOT NULL, `note` TEXT, " +
                "`color` TEXT NOT NULL, `style` TEXT NOT NULL, `chapterTitle` TEXT, `progression` REAL NOT NULL, " +
                "`createdAtEpochMillis` INTEGER NOT NULL, `updatedAtEpochMillis` INTEGER NOT NULL, " +
                "`remoteId` TEXT, `remoteUpdatedAtEpochMillis` INTEGER, `syncState` TEXT, `deletedAtEpochMillis` INTEGER, " +
                "PRIMARY KEY(`id`))",
        )
        database.execSQL(
            "CREATE INDEX IF NOT EXISTS `index_annotations_itemId` ON `annotations` (`itemId`)",
        )
        database.execSQL(
            "CREATE INDEX IF NOT EXISTS `index_annotations_sourceType_syncState` ON `annotations` (`sourceType`, `syncState`)",
        )
    }
}
