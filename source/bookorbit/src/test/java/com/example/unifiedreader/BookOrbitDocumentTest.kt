package com.example.unifiedreader

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitDocumentTest {
    private val context = ApplicationProvider.getApplicationContext<Context>()

    private suspend fun OrbitFixture.syncBook(version: Int): ReadableItem {
        val book = card(3090).dropLast(1) + ""","coverVersion":"$version"}"""
        pages += page(0, 1, book)
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        return checkNotNull(writer.rows.items.single().toDomainOrNull())
    }

    @Test
    fun coverReplacementChangesOnlyTheCoverIdentity() = orbitTest {
        connectAndChooseAll(SourceType.KAVITA.profile.serverUrlExample)
        val cache = BookOrbitDocumentReadCache(context, store, connectivity, server)
        val downloads = BookOrbitContentRepository(context, store, server)
        val covers = BookOrbitCoverAccess(store, server)
        val original = syncBook(1)
        val temporary = checkNotNull(cache.documentUriForReading(original))
        val permanent = checkNotNull(downloads.downloadToLocalStorage(original))
        val changed = syncBook(2)
        assertNotEquals(covers.backfillTarget(original).baseFileName, covers.backfillTarget(changed).baseFileName)
        assertFalse(form.password in changed.coverUrl.orEmpty())
        assertEquals(permanent, downloads.storedDocumentUri(changed))
        assertTrue(cache.hasCachedDocument(changed))

        assertEquals(temporary, cache.documentUriForReading(changed))
    }

    @Test
    fun backupSyncKeepsBothOfflineFiles() = orbitTest {
        connectAndChooseAll(SourceType.KAVITA.profile.serverUrlExample)
        val cache = BookOrbitDocumentReadCache(context, store, connectivity, server)
        val downloads = BookOrbitContentRepository(context, store, server)
        val original = syncBook(1)
        val temporary = checkNotNull(cache.documentUriForReading(original))
        val permanent = checkNotNull(downloads.downloadToLocalStorage(original))
        primaryOffline = true
        val backup = syncBook(1)
        assertNotEquals(original.coverUrl, backup.coverUrl)
        connectivity.markUnavailable(SourceType.BOOKORBIT)
        assertEquals(temporary, cache.documentUriForReading(backup))
        assertEquals(permanent, downloads.storedDocumentUri(backup))
        assertEquals(setOf(backup.id), downloads.storedDocumentItemIds(listOf(backup)))
        assertNull(downloads.storedDocumentUri(backup.copy(remoteFileId = "42")))
        assertEquals(2, routes.count { it.endsWith("/download") })
    }

    @Test
    fun partialContentNeverPublishesEvenWithMatchingLength() =
        rejectDownload(HttpStatusCode.PartialContent, 8)

    @Test
    fun shortResponseNeverPublishes() = rejectDownload(HttpStatusCode.OK, 9)

    @Test
    fun oversizedResponseNeverPublishes() = rejectDownload(HttpStatusCode.OK, 7)

    private fun rejectDownload(statusCode: HttpStatusCode, length: Int) = orbitTest {
        connectAndChooseAll()
        val item = syncBook(1)
        val cache = BookOrbitDocumentReadCache(context, store, connectivity, server)
        val downloads = BookOrbitContentRepository(context, store, server)
        val directories = listOf(
            File(context.cacheDir, "bookorbit-reader-documents"),
            File(context.filesDir, "bookorbit-documents"),
        )
        downloadStatus = statusCode
        downloadHeaders = headersOf(HttpHeaders.ContentLength, length.toString())
        val opened = runSuspendCatching { cache.documentUriForReading(item) }
        val saved = runSuspendCatching { downloads.downloadToLocalStorage(item) }
        assertTrue(opened.exceptionOrNull() is BookOrbitApiException)
        assertTrue(saved.exceptionOrNull() is BookOrbitApiException)
        assertFalse(cache.hasCachedDocument(item))
        assertNull(downloads.storedDocumentUri(item))
        assertTrue(directories.all { it.listFiles().orEmpty().isEmpty() })
        downloadStatus = HttpStatusCode.OK
        downloadHeaders = headersOf(HttpHeaders.ContentLength, "8")
        assertTrue(cache.documentUriForReading(item) != null)
        assertTrue(downloads.downloadToLocalStorage(item) != null)
    }

    @Test
    fun unexplainedRefusalStopsBothSuperuserDownloads() = orbitTest {
        me = fixture("auth-me-superuser")
        connectAndChooseAll()
        val item = syncBook(1)
        downloadStatus = HttpStatusCode.Forbidden
        val cache = BookOrbitDocumentReadCache(context, store, connectivity, server)
        val downloads = BookOrbitContentRepository(context, store, server)
        val message = "BookOrbit refused this download. Check the key and its access to this library."
        assertEquals(message, runSuspendCatching { cache.documentUriForReading(item) }.exceptionOrNull()?.message)
        assertEquals(message, runSuspendCatching { downloads.downloadToLocalStorage(item) }.exceptionOrNull()?.message)
        assertEquals(2, routes.count { it.endsWith("/download") })
        assertFalse(cache.hasCachedDocument(item))
        assertNull(downloads.storedDocumentUri(item))
    }
}
