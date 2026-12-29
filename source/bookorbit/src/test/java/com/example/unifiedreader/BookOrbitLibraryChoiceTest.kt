package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import java.util.UUID
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class BookOrbitLibraryChoiceTest {
    @Test
    fun idsWithoutConfirmationAndConfirmationWithoutIdsBothRefuseSync() = orbitTest {
        val first = (connect() as SourceConnectExecutionResult.Success).availableLibraries.first().id
        val session = checkNotNull(store.sessionFlow.value)
        for (choice in listOf(LibrarySyncState(ids = setOf(first)), LibrarySyncState(confirmed = true))) {
            store.save(session.copy(librarySync = choice))
            assertEquals(SourceSyncExecutionResult.ChooseLibraries, sync())
            assertEquals(0, writer.commits)
            assertFalse(routes.contains("books/query"))
        }
    }

    @Test
    fun tickingEverythingKeepsNewLibrariesOffAndIgnoresRemovedOnes() = orbitTest {
        libraries = """[{"id":2},{"id":3}]"""
        val shown = connectAndChooseAll().availableLibraries.map { it.id }.toSet()
        libraries = """[{"id":3},{"id":4}]"""
        pages += page(0, 2, card(1, 3) + "," + card(2, 4))
        val synced = sync() as SourceSyncExecutionResult.Success
        assertEquals(listOf("3", "4"), synced.availableLibraries.map { it.remoteId })
        assertEquals(shown, store.sessionFlow.value?.librarySync?.ids)
        assertEquals("bookorbit:library:3", writer.rows.libraries.single().id)
        assertEquals("bookorbit:item:1", writer.rows.items.single().id)
    }

    @Test
    fun reconnectAndAddressOrKeyChangesKeepTheSameInstanceButAReplacementStartsFresh() = orbitTest {
        val library = (connect() as SourceConnectExecutionResult.Success).availableLibraries.single { it.remoteId == "2" }
        management.select(setOf(library.id))
        pages += page(0, 1, card(1))
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        val saved = checkNotNull(store.sessionFlow.value)
        val choice = saved.librarySync
        assertTrue(choice.confirmed)
        assertNotNull(choice.lastSyncedAt)
        assertTrue(connect() is SourceConnectExecutionResult.Success)
        assertEquals(choice, store.sessionFlow.value?.librarySync)

        // Simulate replacing a previous credential, with the same server and library IDs.
        store.save(saved.copy(accessToken = UUID.randomUUID().toString()))
        assertTrue(connect() is SourceConnectExecutionResult.Success)
        assertEquals(choice, store.sessionFlow.value?.librarySync)
        val moved = form.copy(baseUrl = SourceType.KAVITA.profile.serverUrlExample)
        suspend fun reconnect() = (source.prepareConnect(moved) as RemoteSourcePreparation.Ready).executeConnect()
        assertTrue(reconnect() is SourceConnectExecutionResult.Success)
        assertEquals(choice, store.sessionFlow.value?.librarySync)
        info = """{"version":"3.14.0","instanceId":"replacement"}"""
        val replacement = reconnect() as SourceConnectExecutionResult.Success
        assertEquals("replacement", store.sessionFlow.value?.instanceId)
        assertEquals(LibrarySyncState(), replacement.connection.librarySync)
        assertEquals(SourceSyncExecutionResult.ChooseLibraries, sync())
        assertEquals(1, writer.commits)
        assertEquals("bookorbit:item:1", writer.rows.items.single().id)
    }

    @Test
    fun aDifferentInstanceAtTheSameAddressCannotReceiveAnOldSelectionDuringRefresh() = orbitTest {
        connectAndChooseAll()
        info = """{"version":"3.14.0","instanceId":"replacement"}"""
        assertTrue(sync() is SourceSyncExecutionResult.Failure)
        assertFalse(routes.contains("books/query"))
        assertEquals(0, writer.commits)
    }

    @Test
    fun unknownInstanceUsesOnlyTheNormalizedPrimaryAddress() = orbitTest {
        info = """{"version":"3.14.0"}"""
        connectAndChooseAll()
        val saved = checkNotNull(store.sessionFlow.value)
        store.save(saved.copy(baseUrl = saved.baseUrl + "/"))
        val other = SourceType.KAVITA.profile.serverUrlExample
        assertTrue(connect(other) is SourceConnectExecutionResult.Success)
        assertEquals(saved.librarySync, store.sessionFlow.value?.librarySync)
        val moved = source.prepareConnect(form.copy(baseUrl = other)) as RemoteSourcePreparation.Ready
        assertTrue(moved.executeConnect() is SourceConnectExecutionResult.Success)
        assertEquals(LibrarySyncState(), store.sessionFlow.value?.librarySync)
    }
}
