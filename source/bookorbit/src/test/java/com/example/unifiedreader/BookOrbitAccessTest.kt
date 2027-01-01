package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.runSuspendCatching
import java.util.UUID
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitAccessTest {
    @Test
    fun unfinishedSyncHealthAndChooserRefreshBothDirections() = orbitTest {
        val denied = me.replace("library_download", "other")
        me = denied
        connect()
        me = fixture("auth-me-superuser")
        assertEquals(SourceSyncExecutionResult.ChooseLibraries, sync())
        assertTrue(checkNotNull(store.sessionFlow.value).canDownload)
        me = denied
        server.check()
        assertFalse(checkNotNull(store.sessionFlow.value).canDownload)
        me = fixture("auth-me-superuser")
        assertTrue(management.refreshOnOpen)
        management.loadLibraries()
        assertTrue(checkNotNull(store.sessionFlow.value).canDownload)
        assertTrue(checkNotNull(store.sessionFlow.value).librarySync.needsChoice)
        assertFalse(routes.contains("books/query"))
    }

    @Test
    fun changedAccountDoesNotChangeAccess() = orbitTest {
        connect()
        val original = checkNotNull(store.sessionFlow.value)
        me = """{"id":2,"authenticationMethod":"api_key","permissions":[]}"""
        assertTrue(runSuspendCatching { management.loadLibraries() }.isFailure)
        assertTrue(runSuspendCatching { server.check() }.isFailure)
        assertEquals(original, store.sessionFlow.value)
    }

    @Test
    fun onlyPositiveLibraryEvidenceClearsReadOnlyOnRefresh() = orbitTest {
        me = fixture("auth-me-superuser")
        connectAndChooseAll()
        store.save(checkNotNull(store.sessionFlow.value).copy(readOnlyKey = true))
        pages += page(0, 0, "")
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        assertTrue(checkNotNull(store.sessionFlow.value).readOnlyKey)
        me = fixture("auth-me")
        libraries = """[{"id":2,"accessLevel":"viewer"}]"""
        management.loadLibraries()
        assertTrue(checkNotNull(store.sessionFlow.value).readOnlyKey)
        libraries = """[{"id":2,"accessLevel":"editor"}]"""
        management.loadLibraries()
        assertFalse(checkNotNull(store.sessionFlow.value).readOnlyKey)
    }

    @Test
    fun bareRefusalIsDistinctFromCodedErrorsAndLocalDownloadDenial() = orbitTest {
        status = io.ktor.http.HttpStatusCode.Forbidden
        me = "{}"
        assertEquals(REFUSED_REQUEST, (connect() as SourceConnectExecutionResult.Failure).message)
        me = """{"errorCode":"API_KEY_ROUTE_FORBIDDEN"}"""
        assertFalse((connect() as SourceConnectExecutionResult.Failure).message.contains(REFUSED_REQUEST))
    }

    @Test
    fun syncRevokesDownloadWithoutResettingLibrarySelection() = orbitTest {
        me = fixture("auth-me-superuser")
        val library = (connect() as SourceConnectExecutionResult.Success).availableLibraries.first().id
        management.select(setOf(library))
        me = """{"id":1,"authenticationMethod":"api_key","permissions":[]}"""
        pages += page(0, 0, "")
        val result = sync() as SourceSyncExecutionResult.Success
        assertEquals(DOWNLOAD_PERMISSION, result.connection.downloadWarning)
        assertEquals(setOf(library), store.sessionFlow.value?.librarySync?.ids)
    }

    @Test
    fun replacingAnOwnerOrInstanceClearsStatusesButKeepsBooksUntilConfirmedSync() = orbitTest {
        connect()
        val book = orbitItem()
        val rows = StoredRemoteCatalog(emptyList(), listOf(book.toEntity(1)), mapOf(book.id to LibraryReadingStatus.ON_HOLD))
        val session = checkNotNull(store.sessionFlow.value)
        writer.rows = rows
        val renewed = session.copy(accessToken = UUID.randomUUID().toString())
        for (old in listOf(session, renewed, session.copy(baseUrl = "https://other.invalid"))) {
            store.save(old)
            assertTrue(connect() is SourceConnectExecutionResult.Success)
            assertEquals(rows, writer.rows)
        }
        for (old in listOf(session.copy(userId = 99L), session.copy(instanceId = "other"))) {
            writer.rows = rows
            store.save(old)
            assertTrue(connect() is SourceConnectExecutionResult.Success)
            assertEquals(rows.items, writer.rows.items)
            assertTrue(writer.rows.statuses.isEmpty())
        }
    }

    @Test
    fun sameOwnerNewKeyForgetsUnavailableBooks() = orbitTest {
        connect()
        val previous = checkNotNull(store.sessionFlow.value)
        store.save(previous.copy(accessToken = UUID.randomUUID().toString(), goneItems = setOf(1L.localKey())))
        assertTrue(connect() is SourceConnectExecutionResult.Success)
        assertTrue(checkNotNull(store.sessionFlow.value).goneItems.isEmpty())
    }
}
