package com.example.unifiedreader

import android.content.Context
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.remoteLibraryId
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.engine.mock.toByteArray
import io.ktor.http.HttpStatusCode
import java.util.UUID
import java.util.concurrent.CopyOnWriteArrayList
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.job
import kotlinx.coroutines.joinAll
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject

internal val orbit = SourceType.BOOKORBIT
internal fun OrbitCall.savedProgress(): String {
    val results = json.getValue("writes").jsonArray.joinToString { element ->
        val write = element.jsonObject
        val file = write.getValue("fileId")
        val stored = JsonObject(write - "editedAt" + ("updatedAt" to write.getValue("editedAt")))
        """{"fileId":$file,"status":"saved","progress":$stored}"""
    }
    return """{"results":[$results]}"""
}

internal fun orbitItem(id: Long = 2351, file: Long = 2319, format: FormatType = FormatType.EPUB) = ReadableItem(
    id = orbit.remoteItemId(id.toString()), sourceType = orbit, libraryId = orbit.remoteLibraryId("2"),
    remoteId = id.toString(), remoteFileId = file.toString(), remoteFileType = format.name, title = "Sample", format = format,
)

internal data class OrbitCall(val route: String, val body: String, val query: String) {
    val json: JsonObject get() = Json.parseToJsonElement(body).jsonObject
}

internal class OrbitHttpFailure(val status: HttpStatusCode, val body: String = "{}") : RuntimeException()

internal class OrbitReadingDevice(
    databaseName: String?,
    private val answer: (OrbitCall) -> String?,
) : AutoCloseable {
    constructor(answer: (OrbitCall) -> String?) : this(null, answer)

    private val context = ApplicationProvider.getApplicationContext<Context>()
    val db = (if (databaseName == null) Room.inMemoryDatabaseBuilder(context, UnifiedReaderDatabase::class.java)
        else Room.databaseBuilder(context, UnifiedReaderDatabase::class.java, databaseName))
        .allowMainThreadQueries().build()
    val delivery = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    suspend fun delivered() = delivery.coroutineContext.job.children.toList().joinAll()
    val reader = OrbitReader(db)
    val journal = RoomJournalRepository(db.journalDao(), db.remoteCatalogDao())
    val calls = CopyOnWriteArrayList<OrbitCall>()
    var hub: (OrbitCall) -> String = { """{"page":1,"pageSize":100,"total":0,"items":[]}""" }
    var beforeResponse: suspend (OrbitCall) -> Unit = {}
    var failure: HttpStatusCode? = null
    var error = "{}"
    val client = HttpClient(MockEngine { request ->
        val path = request.url.encodedPath.removePrefix("/api/v1/")
        val call = OrbitCall("${request.method.value} $path", request.body.toByteArray().decodeToString(), request.url.encodedQuery)
        calls += call
        beforeResponse(call)
        failure?.let { return@MockEngine respond(error, it) }
        val body = try {
            if (path == "annotations") hub(call) else answer(call)
        } catch (problem: OrbitHttpFailure) {
            return@MockEngine respond(problem.body, problem.status)
        }
        if (body == null) respond("", HttpStatusCode.NoContent) else respond(body)
    })
    val credentials = OrbitStore().apply {
        sessionFlow.value = BookOrbitStoredSession(
            orbit.name, orbit.profile.serverUrlExample, accessToken = UUID.randomUUID().toString(),
            serverVersion = "3.14.0", librarySync = LibrarySyncState(setOf(orbit.remoteLibraryId("2")), true),
        )
    }
    val session get() = checkNotNull(credentials.sessionFlow.value)
    val server = BookOrbitServer(client, credentials)
    val queue = BookOrbitQueue(credentials, server)
    val rows = BookOrbitJournalStore(db, journal, queue)
    private val attempts = BookOrbitAttempts(rows, reader)
    val pusher = BookOrbitSourceJournalPusher(queue, rows, attempts)
    val sync = BookOrbitProgressSyncService(
        queue, reader, BookOrbitProgressUploads(reader, rows, queue), attempts, rows, pusher,
        BookOrbitJournalPull(queue, rows), JournalUploadLocks(),
    )
    val writer = OrbitWriter()
    val catalog = BookOrbitCatalogSyncService(server, credentials, writer, reader, sync)
    suspend fun refresh() {
        check(catalog.sync(session) {} is BookOrbitSyncResult.Synced)
    }
    suspend fun pull(item: ReadableItem = orbitItem(), timeline: Boolean = false) {
        val info = session.copy(features = if (timeline) listOf("reading-timeline") else emptyList())
        val card = com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry(item, null, null, null, null)
        reader.progressStoreForPull().use { progress ->
            queue.run(info) { api ->
                val sync = OrbitJournalSync(OrbitFailures(queue), setOf(item.id))
                BookOrbitJournalPull(queue, rows).pull(api, info, listOf(card), progress, sync)
            }
        }
    }
    fun item() = checkNotNull(writer.rows.items.single().toDomainOrNull())
    suspend fun push(item: ReadableItem = orbitItem()) =
        pusher.pushPendingJournalEntries(listOf(item), pusher.supportedArtifacts)

    override fun close() {
        delivery.cancel()
        client.close()
        db.close()
    }
}

internal class OrbitReader(db: UnifiedReaderDatabase) : ReaderSessionStore {
    private val dao = db.readingProgressDao()
    override val isHydratedFlow = MutableStateFlow(true)
    override val progressByItemIdFlow = MutableStateFlow(emptyMap<String, ReaderProgressSnapshot>())
    override val sessionByItemIdFlow = MutableStateFlow(emptyMap<String, ReaderSessionSnapshot>())
    override fun getProgress(item: ReadableItem) = dao.getByItemId(item.id)?.toSnapshot()
    override fun getSession(item: ReadableItem) = sessionByItemIdFlow.value[item.id]
    override fun replaceSession(itemId: String, replacement: ReaderSessionSnapshot?) {
        if (replacement == null) sessionByItemIdFlow.value -= itemId
        else sessionByItemIdFlow.value += itemId to replacement
    }
    override fun updateSession(itemId: String, pageCount: Int?, preferences: Map<String, String>) = Unit
    override fun restoreItem(itemId: String) = Unit
    override fun clearItem(itemId: String) = clearProgress(itemId)
    override fun clearProgress(itemId: String) {
        dao.deleteByItemId(itemId)
        progressByItemIdFlow.value -= itemId
    }

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) = put(
        ReaderProgressSnapshot(
            item.id, locator.locatorType, locator.page, locator.cfi, locator.percent, isFinished,
            isExplicitUnreadReset, syncState, updatedAtEpochMillis,
        ),
    )

    fun put(row: ReaderProgressSnapshot) {
        dao.insertOrReplace(row.toEntity())
        progressByItemIdFlow.value += row.itemId to row
    }

    override suspend fun replaceProgressIfCurrent(expected: ReaderProgressSnapshot, replacement: ReaderProgressSnapshot?): Boolean {
        if (dao.getByItemId(expected.itemId)?.toSnapshot() != expected) return false
        if (replacement == null) clearProgress(expected.itemId) else put(replacement)
        return true
    }
}
