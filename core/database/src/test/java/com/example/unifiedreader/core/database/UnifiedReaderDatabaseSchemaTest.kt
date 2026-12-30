package com.example.unifiedreader.core.database

import androidx.room.Room
import androidx.room.testing.MigrationTestHelper
import androidx.sqlite.db.framework.FrameworkSQLiteOpenHelperFactory
import androidx.test.core.app.ApplicationProvider
import androidx.test.platform.app.InstrumentationRegistry
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/**
 * Migrations checked against the schemas Room exports to `core/database/schemas/`, so a migration that
 * leaves a column, index or default different from what the entities declare fails here rather than on a
 * device. The schemas start at 36; every later version must add its file.
 */
@RunWith(RobolectricTestRunner::class)
class UnifiedReaderDatabaseSchemaTest {
    @get:Rule
    val helper = MigrationTestHelper(
        InstrumentationRegistry.getInstrumentation(),
        UnifiedReaderDatabase::class.java,
        emptyList(),
        FrameworkSQLiteOpenHelperFactory(),
    )

    @Test
    fun `migration 36 to 37 gives the exported 37 schema and keeps server lists`() {
        val name = "schema-36-37-${System.nanoTime()}"
        helper.createDatabase(name, 36).use { database ->
            database.execSQL(
                """
                INSERT INTO server_lists (id, sourceType, kind, remoteId, name, isPublic, isOwned, remoteItemCount,
                    orderMode, hideFinished, syncedAtEpochMillis)
                VALUES ('kavita:1', 'KAVITA', 'READING_LIST', '1', 'Crisis', 1, 0, 12, 'SERVER', 0, 5)
                """.trimIndent(),
            )
        }

        helper.runMigrationsAndValidate(name, 37, true, MIGRATION_36_37).use { database ->
            database.query("SELECT name, startYear, endYear FROM server_lists WHERE id = 'kavita:1'").use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals("Crisis", cursor.getString(0))
                assertTrue(cursor.isNull(1))
                assertTrue(cursor.isNull(2))
            }
        }
    }

    @Test
    fun `migration 37 to 38 gives the exported 38 schema and keeps list preferences`() {
        val fromVersion = 37
        val toVersion = 38
        val name = "schema-$fromVersion-$toVersion-${System.nanoTime()}"
        helper.createDatabase(name, fromVersion).use { database ->
            database.execSQL(
                """
                INSERT INTO list_preferences (listId, pinnedAtEpochMillis, hidden, openedAtEpochMillis)
                VALUES ('kavita:shelf:4', NULL, 1, 0)
                """.trimIndent(),
            )
        }

        helper.runMigrationsAndValidate(name, toVersion, true, MIGRATION_37_38).use { database ->
            database.query("SELECT hidden FROM list_preferences WHERE listId = 'kavita:shelf:4'").use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals(1, cursor.getInt(0))
            }
            database.execSQL(
                """
                INSERT INTO annotations (id, itemId, sourceType, libraryId, kind, locatorJson, text, color, style,
                    progression, createdAtEpochMillis, updatedAtEpochMillis)
                VALUES ('98106065-a9ab-40a8-919e-1ee1388c9576', 'grimmory:7', 'GRIMMORY', 'grimmory:lib', 'highlight',
                    '{"href":"chapter.xhtml"}', 'A passage', 'yellow', 'highlight', 0.25, 1, 1)
                """.trimIndent(),
            )
            database.query("SELECT * FROM annotations WHERE id = '98106065-a9ab-40a8-919e-1ee1388c9576'").use { cursor ->
                assertTrue(cursor.moveToFirst())
                assertEquals("A passage", cursor.getString(cursor.getColumnIndexOrThrow("text")))
                val nullableColumns = listOf(
                    "cfi", "note", "chapterTitle", "remoteId", "remoteUpdatedAtEpochMillis", "syncState", "deletedAtEpochMillis",
                )
                nullableColumns.forEach { column ->
                    assertTrue(column, cursor.isNull(cursor.getColumnIndexOrThrow(column)))
                }
            }
        }
    }

    @Test
    fun migration38To39KeepsLegacyHighlightsLocalOnly() {
        val name = "schema-38-39-${System.nanoTime()}"
        helper.createDatabase(name, 38).use { database ->
            database.execSQL(
                """
                INSERT INTO annotations (id, itemId, sourceType, libraryId, kind, locatorJson, text, color, style,
                    progression, createdAtEpochMillis, updatedAtEpochMillis, note)
                VALUES ('a', 'bookorbit:item:1', 'BOOKORBIT', 'Sample', 'highlight', '{}', 'Sample', 'pink',
                    'highlight', 0.25, 1, 1, 'Sample note')
                """.trimIndent(),
            )
        }
        helper.runMigrationsAndValidate(name, 39, true, MIGRATION_38_39).use { database ->
            database.query("SELECT note, syncState, owner, remoteColor, resolvedFile, remoteFingerprint FROM annotations").use {
                assertTrue(it.moveToFirst())
                assertEquals("Sample note", it.getString(0))
                assertEquals("LOCAL_ONLY", it.getString(1))
                for (column in 2 until it.columnCount) assertTrue(it.isNull(column))
            }
        }
    }

    @Test
    fun `room opens a version 36 database at the current version with every migration`() {
        val name = "schema-36-current-${System.nanoTime()}"
        helper.createDatabase(name, 36).close()

        val database = Room.databaseBuilder(
            ApplicationProvider.getApplicationContext(),
            UnifiedReaderDatabase::class.java,
            name,
        )
            .addMigrations(*allMigrations)
            .allowMainThreadQueries()
            .build()
        // Opening runs the migrations and checks the result against the entities.
        database.openHelper.writableDatabase
        helper.closeWhenFinished(database)
    }

    @Test
    fun `every version from 36 on has an exported schema`() {
        val schemas = File(System.getProperty("user.dir"))
            .resolve("schemas/com.example.unifiedreader.core.database.UnifiedReaderDatabase")
        val versions = schemas.listFiles { file -> file.extension == "json" }
            ?.mapNotNull { file -> file.nameWithoutExtension.toIntOrNull() }
            ?.sorted()
            .orEmpty()
        val latest = allMigrations.maxOf { migration -> migration.endVersion }
        assertEquals((36..latest).toList(), versions)
    }
}
