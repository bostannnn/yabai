package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.ItemJournalEntryEntity
import com.example.unifiedreader.core.database.entity.JournalReadingEventEntity
import com.example.unifiedreader.core.database.entity.JournalReadingSessionEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryReadingSessionRequest
import com.example.unifiedreader.data.grimmory.pushDirtyGrimmoryJournalEntries
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.pushDirtyKavitaJournalEntries
import com.example.unifiedreader.feature.journal.JournalStateComputer
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import java.lang.reflect.Proxy
import java.time.Instant
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

/** Integration lives in app, which already depends on Room, Journal and both servers' push implementations. */
@RunWith(RobolectricTestRunner::class)
class UnknownJournalSourceIntegrationTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var repository: RoomJournalRepository

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        repository = RoomJournalRepository(
            database.journalDao(), database.remoteCatalogDao(),
            stateComputer = JournalStateComputer { NOW }, nowEpochMillis = { NOW }, ioDispatcher = Dispatchers.Unconfined,
        )
    }

    @After
    fun tearDown() = database.close()

    @Test
    fun `journal rows totals per-source counts and write snapshot omit unknown sources`() = runTest {
        SourceType.entries.forEach { seed(it.name, SyncState.DIRTY) }
        val before = repository.observeSnapshot().first()
        val writesBefore = repository.observeWriteState().first()
        assertEquals(SourceType.entries.size, before.events.size)
        assertEquals(SourceType.entries.associateWith { 1 }, before.monthStats.sourceCounts)
        assertEquals(SourceType.entries.size, before.monthStats.booksFinished)
        assertEquals(SourceType.entries.size * DURATION, before.monthStats.readingTimeMillis)
        val hidden = seedUnknown()

        assertEquals(before, repository.observeSnapshot().first())
        assertEquals(writesBefore, repository.observeWriteState().first())
        hidden.forEach { id -> assertTrue(repository.getReadingSessionsForItem(id).isEmpty()) }
        SourceType.entries.forEach { source ->
            assertEquals(listOf("${source.name}:DIRTY"), repository.getDirtyJournalEntriesForSource(source).map { it.itemId })
            assertEquals(listOf("${source.name}:DIRTY"), repository.getDirtyReadingSessionsForSource(source).map { it.itemId })
        }
        assertEquals(SourceType.entries.size + hidden.size, database.journalDao().observeReadingSessions().first().size)
    }

    @Test
    fun `server pushes and cache refresh leave hidden sessions dates and entries byte for byte unchanged`() = runTest {
        seed(SourceType.GRIMMORY.name, SyncState.DIRTY)
        seed(SourceType.KAVITA.name, SyncState.DIRTY)
        val hiddenIds = seedUnknown()
        val dao = database.journalDao()
        val hiddenSessions = dao.observeReadingSessions().first().filter { it.sourceType == UNKNOWN }
        val hiddenEvents = dao.getReadingEvents().filter { it.sourceType == UNKNOWN }
        val hiddenEntries = dao.observeJournalEntries().first().filter { it.sourceType == UNKNOWN }
        val pushed = mutableListOf<GrimmoryReadingSessionRequest>()
        val grimmory = sessionApi(pushed)
        val kavita = unusedKavitaApi()
        val knownItem = item("GRIMMORY:DIRTY")
        // Even a catalog id match must not make an unknown stored session eligible for another server's push.
        val items = listOf(knownItem) + hiddenIds.map(::item)
        assertTrue(pushDirtyGrimmoryJournalEntries(
            api = grimmory, accessToken = "test", entries = items, journalRepository = repository,
            pushJournalEntries = false,
        ).isEmpty())
        assertEquals(1, pushed.size)
        assertEquals(Instant.ofEpochMilli(NOW - DURATION).toString(), pushed.single().startTime)
        assertEquals(Instant.ofEpochMilli(NOW).toString(), pushed.single().endTime)
        assertEquals("CLEAN", dao.getReadingSessionsForItem(knownItem.id).single().syncState)

        // The whole-catalog branch settles missing known reviews locally, without touching unknown rows.
        assertTrue(pushDirtyGrimmoryJournalEntries(
            api = grimmory, accessToken = "test", entries = emptyList(), journalRepository = repository,
            itemsAreWholeCatalog = true,
        ).isEmpty())
        assertTrue(pushDirtyKavitaJournalEntries(
            api = kavita, accessToken = "test", entries = emptyList(), journalRepository = repository,
            itemsAreWholeCatalog = true,
        ).isEmpty())
        SourceType.entries.forEach { source ->
            dao.markLocalReadingSessionsCleanForSource(source.name)
            dao.replaceCleanSourceJournalCache(source.name, emptyList(), emptyList())
        }
        assertEquals(hiddenSessions, dao.observeReadingSessions().first().filter { it.sourceType == UNKNOWN })
        assertEquals(hiddenEvents, dao.getReadingEvents().filter { it.sourceType == UNKNOWN })
        assertEquals(hiddenEntries, dao.observeJournalEntries().first().filter { it.sourceType == UNKNOWN })
        assertEquals(1, pushed.size)
    }

    private fun seedUnknown(): List<String> = listOf(SyncState.DIRTY, SyncState.FAILED, SyncState.CLEAN, SyncState.LOCAL_ONLY)
        .map { state -> seed(UNKNOWN, state) }

    private fun seed(source: String, state: SyncState): String {
        val id = "$source:${state.name}"
        database.journalDao().insertReadingEvent(JournalReadingEventEntity(
            id = "event:$id", itemId = id, sourceType = source, libraryId = "library", itemTitle = id, coverUrl = null,
            itemKind = "BOOK", format = "EPUB", eventType = "FINISHED", fromPercent = 0.0, toPercent = 1.0,
            fromPage = 0, toPage = 10, pageCount = 10, occurredAtEpochMillis = NOW, syncState = state.name,
        ))
        database.journalDao().insertReadingSession(JournalReadingSessionEntity(
            id = "local:$id", itemId = id, sourceType = source, libraryId = "library", itemTitle = id, coverUrl = null,
            itemKind = "BOOK", format = "EPUB", mediaType = "BOOK", startedAtEpochMillis = NOW - DURATION,
            endedAtEpochMillis = NOW, durationMillis = DURATION, fromPercent = 0.0, toPercent = 1.0,
            fromPage = 0, toPage = 10, pageCount = 10, remoteUpdatedAtEpochMillis = NOW, syncState = state.name,
        ))
        database.journalDao().insertJournalEntry(ItemJournalEntryEntity(
            itemId = id, sourceType = source, libraryId = "library", itemTitle = id, coverUrl = null,
            itemKind = "BOOK", format = "EPUB", rating = 7, reviewText = "Review", reviewedAtEpochMillis = NOW,
            updatedAtEpochMillis = NOW, remoteReviewNoteId = "note:$id", syncState = state.name,
        ))
        return id
    }
}

private const val UNKNOWN = "FUTURE_SERVER"
private val NOW = Instant.parse("2026-12-10T12:00:00Z").toEpochMilli()
private const val DURATION = 60_000L

private fun item(id: String) = ReadableItem(
    id = id, sourceType = SourceType.GRIMMORY, libraryId = "library", title = id, format = FormatType.EPUB,
    remoteId = "1", pageCount = 10,
)

private fun sessionApi(pushed: MutableList<GrimmoryReadingSessionRequest>): GrimmoryApi = Proxy.newProxyInstance(
    GrimmoryApi::class.java.classLoader, arrayOf(GrimmoryApi::class.java),
) { _, method, args ->
    check(method.name == "createReadingSession") { "Unexpected API call: ${method.name}" }
    pushed += args[1] as GrimmoryReadingSessionRequest
    Unit
} as GrimmoryApi

private fun unusedKavitaApi(): KavitaApi = Proxy.newProxyInstance(
    KavitaApi::class.java.classLoader, arrayOf(KavitaApi::class.java),
) { _, method, _ -> error("Unexpected API call: ${method.name}") } as KavitaApi
