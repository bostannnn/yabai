package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import io.ktor.http.HttpStatusCode
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitSourceTest {
    @Test
    fun keyAloneConnectsAndCanBeReusedOnlyAtTheSavedAddresses() = orbitTest {
        assertTrue(form.canSubmit)
        assertFalse(form.copy(password = "").canSubmit)
        val success = connect() as SourceConnectExecutionResult.Success
        assertEquals(listOf("app-info", "auth/me", "libraries"), routes)
        assertEquals(3, success.availableLibraries.size)
        assertEquals(0, writer.commits)
        val session = checkNotNull(store.sessionFlow.value)
        assertTrue(session.canDownload)
        assertFalse(success.connection.newerThanTested)
        assertTrue(success.connection.hasStoredSession)
        assertEquals("", success.connection.password)
        assertEquals("", session.username)
        assertNull(session.refreshToken)
        assertTrue(success.connection.copy(username = "ignored").withCurrentStoredFlag(session).hasStoredSession)
        val other = success.connection.copy(backupBaseUrl = SourceType.KAVITA.profile.serverUrlExample)
        assertFalse(other.withCurrentStoredFlag(session).hasStoredSession)
        assertTrue(source.prepareConnect(other) is RemoteSourcePreparation.Invalid)
        assertTrue(source.prepareConnect(success.connection) is RemoteSourcePreparation.Ready)
        assertEquals(RemoteSourceHealthCheckResult.Online, server.check())
    }

    @Test
    fun syncRemembersTheBackupAfterANetworkFailureButDoesNotRetryARejectedKey() = orbitTest {
        val backup = SourceType.KAVITA.profile.serverUrlExample
        status = HttpStatusCode.Unauthorized
        assertTrue(connect(backup) is SourceConnectExecutionResult.Failure)
        assertEquals(listOf("app-info", "auth/me"), routes)
        status = HttpStatusCode.OK
        assertTrue(connect(backup) is SourceConnectExecutionResult.Success)
        assertEquals(address, store.sessionFlow.value?.activeBaseUrl)
        primaryOffline = true
        pages += page(0, 1, card(1))
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        assertEquals(backup, store.sessionFlow.value?.activeBaseUrl)
        assertEquals(listOf("app-info", "app-info", "auth/me", "libraries", "books/query"), routes.takeLast(5))
    }

    @Test
    fun disabledKeysTakePrecedenceOverUnauthorized() = orbitTest {
        status = HttpStatusCode.Unauthorized
        me = "{}"
        assertTrue((connect() as SourceConnectExecutionResult.Failure).message.contains("wrong or has expired"))
        me = """{"errorCode":"API_KEYS_DISABLED"}"""
        assertTrue((connect() as SourceConnectExecutionResult.Failure).message.contains("turned off"))
        assertNull(store.sessionFlow.value)
    }

    @Test
    fun wrongServerAndOldVersionAreRejected() = orbitTest {
        info = "<html>"
        val wrong = (connect() as SourceConnectExecutionResult.Failure).message
        assertTrue(wrong.contains("address"))
        info = """{"version":"3.13.99"}"""
        assertTrue((connect() as SourceConnectExecutionResult.Failure).message.contains("Update BookOrbit"))
        assertEquals(listOf("app-info", "app-info"), routes)
        info = fixture("app-info")
        status = HttpStatusCode.NotFound
        assertEquals(wrong, (connect() as SourceConnectExecutionResult.Failure).message)
        assertNull(store.sessionFlow.value)
    }

    @Test
    fun newerVersionAndReadOnlyKeyWithoutDownloadsAreWarnings() = orbitTest {
        info = """{"version":"v3.15.0"}"""
        me = me.replace("library_download", "another_permission")
        val success = connect() as SourceConnectExecutionResult.Success
        assertTrue(success.connection.newerThanTested)
        assertFalse(success.connection.isError)
        assertTrue(success.connection.message.orEmpty().contains(DOWNLOAD_PERMISSION))
        assertFalse(checkNotNull(store.sessionFlow.value).canDownload)
        assertTrue(source.refreshedConnectionState(form).newerThanTested)
    }

    @Test
    fun queryCountsAllPagesButCommitsOnlySelectedBooks() = orbitTest {
        connect()
        selection = LibraryFilterState(libraries = setOf("bookorbit:library:2"))
        pages += page(0, 201, (1..200).joinToString { card(it, library = 3) })
        pages += page(1, 201, card(3090))
        val success = sync() as SourceSyncExecutionResult.Success
        assertEquals(1, success.itemCount)
        assertEquals(3, success.availableLibraries.size)
        assertEquals("bookorbit:library:2", writer.rows.libraries.single().id)
        assertEquals("bookorbit:item:3090", writer.rows.items.single().id)
        assertEquals("3058", writer.rows.items.single().remoteFileId)
        assertEquals(2, routes.count { it == "app-info" })
        assertEquals(2, bodies.size)
        bodies.forEachIndexed { index, body -> assertTrue(body.contains(""""page":$index,"size":200""")) }
    }

    @Test
    fun incompleteOrUnreadableCatalogNeverReplacesLocalRows() = orbitTest {
        connect()
        pages += page(0, 2, card(1) + "," + card(2))
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        val saved = writer.rows
        pages += page(0, 201, (1..200).joinToString { card(it) })
        pages += page(1, 201, "")
        assertTrue((sync() as SourceSyncExecutionResult.Failure).message.contains("previous library"))
        info = """{"version":"3.15.0"}"""
        pages += "{}"
        val error = sync() as SourceSyncExecutionResult.Failure
        assertTrue(error.message.contains("3.15.0"))
        assertTrue(error.connection.newerThanTested)
        assertTrue(form.withStoredSession(store.sessionFlow.value).newerThanTested)
        assertEquals(saved, writer.rows)
        assertEquals(1, writer.commits)
        pages += page(0, 2, card(2) + "," + card(3, format = "cbz"))
        assertTrue((sync() as SourceSyncExecutionResult.Success).connection.newerThanTested)
        assertEquals("bookorbit:item:2", writer.rows.items.single().id)
        assertEquals(2, writer.commits)
    }

    @Test
    fun coverUsesAuthenticatedThumbnailWithoutAQueryAndDetailSuppliesDescription() = orbitTest {
        connect()
        pages += page(0, 1, card(3090))
        sync()
        val item = checkNotNull(writer.rows.items.single().toDomainOrNull())
        val access = BookOrbitCoverAccess(store, server)
        assertEquals("$address/api/v1/books/3090/thumbnail", access.remoteCoverUrl(item))
        val bytes = access.thumbnail(address, checkNotNull(store.sessionFlow.value), item)
        assertEquals("image", bytes.decodeToString())
        assertEquals("books/3090/thumbnail", routes.last())
        assertEquals("Sample description 7", BookOrbitBookDescriptionSource(store, server).fetch(item)?.text)
    }
}
