package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.reader.core.DownloadDeniedException
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitStorageTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()

    @Test
    fun savedKeyAndServerFactsRoundTripThroughTheEncryptedStore() = orbitTest {
        me = me.replace("library_download", "another_permission")
        connectAndChooseAll()
        me = fixture("auth-me-superuser")
        libraries = libraries.replace("98", "100")
        pages += page(0, 1, card(1))
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        management.showSeries("bookorbit:library:2", true)
        val session = checkNotNull(store.sessionFlow.value).copy(
            progressEchoes = mapOf(2319L to 1_798_589_449_748L), goneItems = setOf(42L.localKey()),
        )
        assertTrue(session.librarySync.showsSeries("bookorbit:library:2"))
        assertTrue(session.userId != null)
        assertTrue(!session.instanceId.isNullOrBlank())
        assertTrue(session.librarySync.confirmed && session.librarySync.ids.isNotEmpty())
        assertTrue(session.librarySync.lastSyncedAt != null)
        val prefs = context.credentialPreferences("orbit-test-${System.nanoTime()}")
        val cipher = object : GrimmoryCredentialCipher {
            override fun encrypt(value: String) = "encoded-" + value.reversed()
            override fun decrypt(value: String) = value.removePrefix("encoded-").reversed()
        }
        SharedPreferencesBookOrbitCredentialStore(prefs, cipher).save(session)
        assertTrue(prefs.all.values.all { it.toString().startsWith("encoded-") })
        assertFalse(prefs.all.values.contains(session.accessToken))
        val restored = SharedPreferencesBookOrbitCredentialStore(prefs, cipher)
        assertEquals(session, restored.sessionFlow.value)
        assertEquals(100.0, restored.sessionFlow.value?.finishThresholds?.get(orbitItem().libraryId))
        assertTrue(restored.sessionFlow.value?.canDownload == true)
        restored.clear()
        assertTrue(prefs.all.isEmpty())
    }

    @Test
    fun switchingLibrariesDropsUncheckedBooksAndRejectsAnEmptySelection() = orbitTest {
        val libraries = (connect() as SourceConnectExecutionResult.Success).availableLibraries
        val first = libraries.single { it.remoteId == "2" }.id
        val second = libraries.single { it.remoteId == "3" }.id
        val books = page(0, 2, card(1) + "," + card(2, library = 3))
        management.select(setOf(first, second))
        pages += books
        assertEquals(2, (sync() as SourceSyncExecutionResult.Success).itemCount)
        management.select(setOf(second))
        assertTrue(runSuspendCatching { management.select(emptySet()) }.isFailure)
        assertEquals(setOf(first, second), store.sessionFlow.value?.librarySync?.ids)
        pages += books
        assertEquals(1, (sync() as SourceSyncExecutionResult.Success).itemCount)
        assertEquals(second, writer.rows.libraries.single().id)
        assertEquals("bookorbit:item:2", writer.rows.items.single().id)
    }

    @Test
    fun missingPermissionBlocksBothPathsAndSyncCanRestoreAccess() = checkRestoration("auth-me")

    @Test
    fun superuserSyncRestoresBothDownloadPaths() = checkRestoration("auth-me-superuser")

    private fun checkRestoration(answer: String) = orbitTest {
        me = me.replace("library_download", "another_permission")
        connectAndChooseAll()
        pages += page(0, 1, card(3090))
        sync()
        val item = checkNotNull(writer.rows.items.single().toDomainOrNull())
        val cache = BookOrbitDocumentReadCache(context, store, connectivity, server)
        val downloads = BookOrbitContentRepository(context, store, server)
        val open = runSuspendCatching { cache.documentUriForReading(item) }.exceptionOrNull()
        val save = runSuspendCatching { downloads.downloadToLocalStorage(item) }.exceptionOrNull()
        assertTrue(open is DownloadDeniedException)
        assertEquals(DOWNLOAD_PERMISSION, open?.message)
        assertEquals(DOWNLOAD_PERMISSION, save?.message)
        assertFalse(routes.any { it.endsWith("/download") })
        me = fixture(answer)
        pages += page(0, 1, card(3090))
        sync()
        val temporary = checkNotNull(cache.documentUriForReading(item))
        assertEquals("document", File(checkNotNull(temporary.path)).readText())
        assertNull(downloads.storedDocumentUri(item))
        connectivity.markUnavailable(SourceType.BOOKORBIT)
        assertEquals(temporary, cache.documentUriForReading(item))
        connectivity.markReachable(SourceType.BOOKORBIT)
        val permanent = checkNotNull(downloads.downloadToLocalStorage(item))
        assertEquals(permanent, downloads.storedDocumentUri(item))
        assertEquals(2, routes.count { it == "books/files/3058/download" })
    }
}
