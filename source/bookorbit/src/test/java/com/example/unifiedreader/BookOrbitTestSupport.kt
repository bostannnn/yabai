package com.example.unifiedreader

import com.example.unifiedreader.core.database.dao.CatalogStatuses
import com.example.unifiedreader.core.database.entity.LibraryEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.RemoteCatalogSyncGroupEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.http.Headers
import io.ktor.http.HttpStatusCode
import java.net.ConnectException
import java.util.UUID
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.runTest

internal fun fixture(name: String) = checkNotNull(
    OrbitFixture::class.java.getResourceAsStream("/bookorbit/v3.14.0/$name.json"),
).bufferedReader().use { it.readText() }

internal class OrbitStore : BookOrbitCredentialStore, OrbitIndexOwner {
    override val index = OrbitIndexStore()
    override val sessionFlow = MutableStateFlow<BookOrbitStoredSession?>(null)
    var failSave = false
    override suspend fun save(session: BookOrbitStoredSession) {
        check(!failSave)
        sessionFlow.value = session
    }
    override suspend fun clear() { sessionFlow.value = null }
}

internal class OrbitWriter : RemoteCatalogWriter {
    var rows = StoredRemoteCatalog(emptyList(), emptyList())
    var commits = 0
    var lastDelta: RemoteCatalogDelta? = null

    override suspend fun getStoredSourceCatalog(sourceType: SourceType) = rows
    override suspend fun getItemsForSourceType(sourceType: SourceType): List<ReadableItem> {
        check(sourceType == SourceType.BOOKORBIT)
        return rows.items.mapNotNull { it.toDomainOrNull() }
    }
    override suspend fun replaceSourceCatalog(
        sourceType: SourceType,
        libraries: List<LibraryEntity>,
        items: List<ReadableItemEntity>,
        syncGroups: List<RemoteCatalogSyncGroupEntity>,
        statuses: CatalogStatuses,
    ) {
        error("Expected an incremental catalog write")
    }

    override suspend fun clearSourceStatuses(sourceType: SourceType) {
        check(sourceType == SourceType.BOOKORBIT)
        rows = rows.copy(statuses = emptyMap())
    }

    override suspend fun applySourceCatalogDelta(delta: RemoteCatalogDelta) {
        check(delta.sourceType == SourceType.BOOKORBIT)
        commits++
        lastDelta = delta
        val old = rows.byId
        val byId = old - delta.removeItemIds + delta.upsertItems.associateBy { it.id }
        val statuses = rows.statuses.toMutableMap()
        delta.statuses.updates.forEach { (id, value) ->
            if (value == null) statuses.remove(id) else statuses[id] = value
        }
        statuses.keys.retainAll(byId.keys)
        rows = StoredRemoteCatalog(delta.libraries, byId.values.toList(), statuses)
    }
}

internal class OrbitFixture : AutoCloseable {
    private val key = UUID.randomUUID().toString()
    val address = SourceType.BOOKORBIT.profile.serverUrlExample
    val store = OrbitStore()
    val writer = OrbitWriter()
    val connectivity = RemoteSourceConnectivityPolicy()
    val routes = mutableListOf<String>()
    val bodies = mutableListOf<String>()
    var primaryOffline = false
    var info = fixture("app-info")
    var me = fixture("auth-me")
    var status = HttpStatusCode.OK
    var downloadStatus = HttpStatusCode.OK
    var downloadHeaders = Headers.Empty
    var libraries = fixture("libraries")
    val pages = ArrayDeque<String>()
    var series = """{"items":[],"total":0}"""
    var seriesBooks = """{"items":[],"total":0}"""

    private val client = HttpClient(MockEngine { request ->
        check(request.headers["X-Api-Key"] == key)
        check(key !in request.url.toString())
        val route = request.url.encodedPath.removePrefix("/api/v1/")
        routes += route
        if (primaryOffline && request.url.toString().startsWith("$address/")) throw ConnectException()
        if (route == "books/query") {
            check(request.method.value == "POST")
            bodies += request.body.toByteArray().decodeToString()
        } else {
            check(request.method.value == "GET")
        }
        when (route) {
            "app-info" -> respond(info)
            "auth/me" -> respond(me, status)
            "libraries" -> respond(libraries)
            "books/query" -> respond(pages.removeFirst())
            "series" -> respond(series)
            "series/6001/books" -> respond(seriesBooks)
            "cbz/files/5037/pages" -> respond(fixture("cbz-pages"))
            "books/3090/thumbnail" -> respond("image")
            "books/3090" -> respond(fixture("book-detail-epub").replaceFirst("2351", "3090"))
            "books/files/3058/download" -> respond("document", downloadStatus, downloadHeaders)
            else -> error("Unexpected route")
        }
    })
    val server = BookOrbitServer(client, store)
    private val service = BookOrbitCatalogSyncService(server, store, writer, null)
    val source = AppBookOrbitRemoteSource(AppBookOrbitCoordinator(service, store, connectivity), store)
    val management = source.libraryManagement
    val form = RemoteSourceConnectionUiState(SourceType.BOOKORBIT, baseUrl = address, password = key)

    suspend fun connect(backup: String = ""): SourceConnectExecutionResult {
        val ready = source.prepareConnect(form.copy(backupBaseUrl = backup)) as RemoteSourcePreparation.Ready
        val result = ready.executeConnect()
        check(key !in form.toString() && key !in ready.request.toString() && key !in result.toString())
        return result
    }

    suspend fun connectAndChooseAll(backup: String = ""): SourceConnectExecutionResult.Success {
        val result = connect(backup) as SourceConnectExecutionResult.Success
        management.select(result.availableLibraries.map { it.id }.toSet())
        return result
    }

    suspend fun sync(): SourceSyncExecutionResult {
        val ready = source.prepareRefresh(form) as RemoteSourcePreparation.Ready
        return ready.executeSync(ServerConnectionAction.Sync, {}, {})
    }

    override fun close() = client.close()
}

internal fun orbitTest(block: suspend OrbitFixture.() -> Unit) = runTest { OrbitFixture().use { it.block() } }

internal fun page(number: Int, total: Int, items: String) =
    """{"items":[$items],"page":$number,"size":200,"total":$total}"""

internal fun card(id: Int, library: Int = 2, format: String = "epub") =
    """{"id":$id,"libraryId":$library,"files":[{"id":3058,"format":"$format","role":"primary"}]}"""
