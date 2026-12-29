package com.example.unifiedreader.feature.library

import androidx.datastore.preferences.core.mutablePreferencesOf
import androidx.datastore.preferences.core.stringPreferencesKey
import com.example.unifiedreader.core.model.SourceType
import java.io.File
import java.util.Base64
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class SyncLibrarySelectionCodecTest {
    @Test
    fun syncSelectionRetainsTheExistingStorageKeyAndEncoding() {
        val preferences = mutablePreferencesOf()
        val source = SourceType.BOOKORBIT
        val ids = setOf("bookorbit:library:1", "bookorbit:library:2")
        val key = stringPreferencesKey("sync_library_filter_libraries_bookorbit")
        preferences.writeSyncLibraryIds(source, ids)
        val encoded = ids.joinToString(",") { Base64.getUrlEncoder().withoutPadding().encodeToString(it.toByteArray()) }
        assertEquals(encoded, preferences[key])
        assertEquals(ids, preferences.readSyncLibraryIds(source))
        preferences.writeSyncLibraryIds(source, emptySet())
        assertTrue(key !in preferences)
    }

    @Test
    fun syncSelectionStaysOutsideTheLargeBrowseCodec() {
        val root = generateSequence(File(System.getProperty("user.dir")).absoluteFile) { it.parentFile }
            .first { it.resolve("settings.gradle.kts").isFile }
        val directory = root.resolve("feature/library/src/main/java/com/example/unifiedreader/feature/library")
        val browse = directory.resolve("LibraryBrowsePreferencesCodec.kt").readLines()
        assertTrue(browse.size <= 620)
        assertTrue(browse.none { "syncLibrariesKey" in it })
    }
}
