package com.example.unifiedreader

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.feature.settings.ServerLibraryActions
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import java.util.UUID
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitFirstSyncTest {
    private val source = SourceType.BOOKORBIT
    private val store = object : BookOrbitCredentialStore {
        override val sessionFlow = MutableStateFlow<BookOrbitStoredSession?>(null)
        override suspend fun save(session: BookOrbitStoredSession) { sessionFlow.value = session }
        override suspend fun clear() { sessionFlow.value = null }
    }
    private var ids = listOf(1, 2, 3)
    private var queries = 0
    private var lists = 0
    private var failRefresh = false
    private var instance = "first"

    private fun client() = HttpClient(MockEngine { request ->
        when (request.url.encodedPath.removePrefix("/api/v1/")) {
            "app-info" -> respond("""{"version":"3.14.0","instanceId":"$instance"}""")
            "auth/me" -> respond("""{"id":7,"authenticationMethod":"api_key","permissions":["library_download"]}""")
            "libraries" -> {
                lists++
                if (failRefresh) throw java.net.ConnectException()
                respond(ids.joinToString(prefix = "[", postfix = "]") { """{"id":$it}""" })
            }
            "books/query" -> {
                queries++
                val books = ids.joinToString {
                    """{"id":$it,"libraryId":$it,"files":[{"id":$it,"role":"primary","format":"epub"}]}"""
                }
                respond("""{"items":[$books],"total":${ids.size}}""")
            }
            else -> error("Unexpected request")
        }
    })

    private inner class App(
        scope: TestScope,
        client: HttpClient,
        catalog: RoomRemoteCatalogRepository,
        cache: RemoteLibraryCacheStore,
    ) {
        private val fixture = RemoteSourceTestFixture(scope)
        private val service = BookOrbitCatalogSyncService(BookOrbitServer(client, store), store, catalog, null)
        private val remote = AppBookOrbitRemoteSource(
            AppBookOrbitCoordinator(service, store, RemoteSourceConnectivityPolicy()), store,
        )
        private val factory = RemoteSourceConnectionControllerFactory(
            fixture.covers, SourceSyncTimeStore { null }, cache, fixture.pages,
        )
        private val coordinator = AppRemoteSourcesCoordinator(mapOf(source to remote), factory)
        private val state = fixture.stateProvider
        private val update = fixture.updateState
        val connection get() = state().connection(source)

        init {
            fixture.state = AppUiState(selectedSource = source)
            coordinator.initialize(update)
            coordinator.observeStoredSessions(scope.backgroundScope, state, update)
        }

        suspend fun signIn() = coroutineScope {
            coordinator.onServerBaseUrlChanged(source, source.profile.serverUrlExample, update)
            coordinator.onServerPasswordChanged(source, UUID.randomUUID().toString(), update)
            coordinator.connectServer(source, state, update, this)
        }

        suspend fun settingsOrSetup() = coroutineScope { coordinator.refreshServerLibrary(source, state, update, this) }

        // Both Library buttons call refreshSelectedRemoteLibrary.
        suspend fun libraryRefresh() = coroutineScope { coordinator.refreshSelectedRemoteLibrary(state, update, this) }

        private fun actions(scope: CoroutineScope): ServerLibraryActions =
            checkNotNull(coordinator.libraryActions(source, state, update, scope))

        suspend fun openPicker() = coroutineScope { actions(this).open() }
        suspend fun cancel() = coroutineScope { actions(this).cancel() }
        suspend fun group(id: String) = coroutineScope { actions(this).showSeries(id, true) }
        suspend fun confirm(id: String) = coroutineScope { actions(this).sync(setOf(id)) }
    }

    @Test
    fun everyPickerOpenRequestsLibrariesAndFailureKeepsCachedChoices() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val db = Room.inMemoryDatabaseBuilder(context, UnifiedReaderDatabase::class.java).allowMainThreadQueries().build()
        try {
            client().use { http ->
                val catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), scope = backgroundScope)
                val app = App(this, http, catalog, catalog)
                app.signIn()
                val cached = checkNotNull(app.connection.libraryPicker).libraries
                app.cancel()
                failRefresh = true
                repeat(2) { index ->
                    app.openPicker()
                    assertEquals(2 + index, lists)
                    assertEquals(cached, app.connection.availableLibraries)
                    assertEquals(cached, checkNotNull(app.connection.libraryPicker).libraries)
                    app.cancel()
                }
            }
        } finally {
            db.close()
        }
    }

    private suspend fun TestScope.checkFirstLaunch(
        http: HttpClient,
        catalog: RoomRemoteCatalogRepository,
        offered: List<String>,
    ) {
        val setup = App(this, http, catalog, catalog)
        setup.signIn()
        setup.cancelWithoutWriting(offered, catalog)
        setup.settingsOrSetup() // First launch, Sync now
        setup.cancelWithoutWriting(offered, catalog)
        setup.libraryRefresh() // Empty Library, Sync now
        setup.cancelWithoutWriting(offered, catalog)
        setup.libraryRefresh() // Menu, Refresh library
        setup.cancelWithoutWriting(offered, catalog)
        assertEquals(4, lists)
    }

    @Test
    fun firstLaunchSettingsAndBothLibraryActionsRequireConfirmationEvenAfterRestart() = runTest {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val db = Room.inMemoryDatabaseBuilder(context, UnifiedReaderDatabase::class.java).allowMainThreadQueries().build()
        try {
            client().use { http ->
                val catalog = RoomRemoteCatalogRepository(db.remoteCatalogDao(), scope = backgroundScope)
                val offered = ids.map { source.remoteLibraryId(it.toString()) }

                checkFirstLaunch(http, catalog, offered)
                val pending = PendingCache(catalog)
                val restarted = App(this, http, catalog, pending)
                pending.started.await()
                restarted.settingsOrSetup() // Settings while the cached list is still loading
                restarted.cancelWithoutWriting(offered, catalog)
                assertEquals(5, lists)
                pending.release.complete(Unit)

                val emptyCache = object : RemoteLibraryCacheStore by FakeRemoteLibraryCacheStore() {
                    override suspend fun getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String): List<Library> =
                        emptyList()
                }
                val missing = App(this, http, catalog, emptyCache)
                missing.libraryRefresh()
                missing.cancelWithoutWriting(offered, catalog)
                assertEquals(6, lists)
                missing.libraryRefresh()
                missing.confirm(offered[1])
                assertEquals(1, queries)
                assertEquals(listOf(offered[1]), catalog.getItemsForSourceType(source).map { it.libraryId })
                val confirmed = checkNotNull(missing.connection.librarySync)
                assertNotNull(confirmed.lastSyncedAt)
                missing.openPicker()
                assertNotNull(missing.connection.libraryPicker)
                missing.cancel()
                assertEquals(confirmed, store.sessionFlow.value?.librarySync)
                val offeredBefore = missing.connection.availableLibraries
                assertEquals(3, offeredBefore.size)
                missing.group(offered[1])
                testScheduler.runCurrent()
                assertTrue(checkNotNull(missing.connection.librarySync).showsSeries(offered[1]))
                assertEquals(offeredBefore, missing.connection.availableLibraries)
                assertEquals(1, queries)

                ids = listOf(2, 3, 4)
                missing.settingsOrSetup()
                assertEquals(2, queries)
                assertEquals(listOf(offered[1]), catalog.getItemsForSourceType(source).map { it.libraryId })
                val before = catalog.getStoredSourceCatalog(source)
                instance = "second"
                missing.signIn()
                assertEquals(LibrarySyncState(), missing.connection.librarySync)
                assertNotNull(missing.connection.libraryPicker)
                missing.cancel()
                assertEquals(before, catalog.getStoredSourceCatalog(source))
                assertEquals(2, queries)
            }
        } finally {
            db.close()
        }
    }

    private suspend fun App.cancelWithoutWriting(offered: List<String>, catalog: RoomRemoteCatalogRepository) {
        val request = checkNotNull(connection.libraryPicker)
        assertEquals(offered, request.libraries.map { it.id })
        cancel()
        assertNull(connection.libraryPicker)
        assertFalse(connection.isConnecting)
        assertEquals(LibrarySyncState(), store.sessionFlow.value?.librarySync)
        assertEquals(0, queries)
        assertEquals(StoredRemoteCatalog(emptyList(), emptyList()), catalog.getStoredSourceCatalog(source))
    }

    private class PendingCache(private val cache: RemoteLibraryCacheStore) : RemoteLibraryCacheStore by cache {
        val started = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()

        override suspend fun getCachedLibraries(sourceType: SourceType, baseUrl: String, username: String): List<Library> {
            started.complete(Unit)
            release.await()
            return cache.getCachedLibraries(sourceType, baseUrl, username)
        }
    }
}
