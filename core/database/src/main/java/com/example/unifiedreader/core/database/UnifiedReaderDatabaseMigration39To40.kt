package com.example.unifiedreader.core.database

import androidx.room.migration.Migration
import androidx.sqlite.db.SupportSQLiteDatabase

// Room runs the whole upgrade in its transaction. Both legacy tags are six ASCII characters.
// Only these two sources interpreted a tag. Preserve the entire remaining descriptor verbatim.
private const val Tagged = "sourceType IN ('GRIMMORY','BOOKORBIT') AND substr(remoteFileType,1,6) IN ('|hold|','|drop|')"

internal val MIGRATION_39_40 = object : Migration(39, 40) {
    override fun migrate(database: SupportSQLiteDatabase) {
        database.execSQL("CREATE TABLE IF NOT EXISTS reading_set_aside (itemId TEXT NOT NULL PRIMARY KEY, status TEXT NOT NULL)")
        database.execSQL(
            """
            INSERT OR REPLACE INTO reading_set_aside (itemId, status)
            SELECT id, CASE substr(remoteFileType,1,6) WHEN '|hold|' THEN 'ON_HOLD' ELSE 'DROPPED' END
            FROM readable_items WHERE $Tagged
            """.trimIndent(),
        )
        for (table in listOf("readable_items", "library_grid_roots")) {
            database.execSQL("UPDATE $table SET remoteFileType = NULLIF(substr(remoteFileType,7),'') WHERE $Tagged")
        }
    }
}
