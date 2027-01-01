package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.journal.RoomJournalRepository
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.test.runTest
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class DiscardUnsentReadingUseCaseTest {
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val dao = db.journalDao()
    private val book = ReadableItem("grimmory:item:1", SourceType.GRIMMORY, "lib", title = "Book", format = FormatType.EPUB)
    private val other = book.copy(id = "grimmory:item:2")
    private val kavita = book.copy(id = "kavita:item:1", sourceType = SourceType.KAVITA)

    @After
    fun close() = db.close()

    @Test
    fun discardChecksEveryNonCleanPositionButOnlyPendingJournalRows() = runTest {
        val reader = openReader()
        val discard = DiscardUnsentReadingUseCase(db, reader, JournalUploadLocks())
        for (state in SyncState.entries) {
            val item = book.copy(id = "grimmory:item:${state.ordinal}")
            reader.saveProgress(item, ReaderLocator(LocatorType.PAGE, page = 2), syncState = state, pageCount = 10)
            reader.flushPendingWrites()
            val review = entry(item).copy(syncState = state)
            val time = session(item).copy(syncState = state)
            dao.insertJournalEntry(review.toEntity())
            dao.insertReadingSession(time.toEntity())
            val position = checkNotNull(reader.getProgress(item))
            discard(item.id, listOf(position, review, time))
            reader.flushPendingWrites()
            val pending = state in setOf(SyncState.DIRTY, SyncState.FAILED)
            val kept = position.takeIf { state == SyncState.CLEAN }
            assertEquals(state.name, kept, reader.getProgress(item))
            assertEquals(state.name, kept?.toEntity(), db.readingProgressDao().getByItemId(item.id))
            assertEquals(state.name, listOf(time.toEntity()).filterNot { pending }, dao.getReadingSessionsForItem(item.id))
            val result = if (pending) review.copy(syncState = SyncState.CLEAN) else review
            assertEquals(state.name, result.toEntity(), dao.getJournalEntry(item.id))
        }
    }

    @Test
    fun keepUsesOnlyPendingStoredEventsEntriesAndSessions() = runTest {
        val journal = RoomJournalRepository(dao, db.remoteCatalogDao())
        val keep = KeepUploadsOnDeviceUseCase(ReaderSessionProgressStoreAdapter(openReader()), journal)
        for (state in SyncState.entries) {
            val item = book.copy(id = "grimmory:item:${state.ordinal}")
            val event = JournalReadingEvent(
                "event:${item.id}", item.id, item.sourceType, item.libraryId, item.title, null, item.kind, item.format,
                JournalReadingEventType.FINISHED, 0.0, 1.0, null, null, null, 123L, syncState = state,
            )
            dao.insertReadingEvent(event.toEntity())
            dao.insertJournalEntry(entry(item).copy(syncState = state).toEntity())
            dao.insertReadingSession(session(item).copy(syncState = state).toEntity())
            keep(setOf(item.id))
            val expected = when (state) {
                SyncState.DIRTY, SyncState.FAILED -> SyncState.LOCAL_ONLY
                SyncState.CLEAN, SyncState.LOCAL_ONLY, SyncState.SYNCING -> state
            }
            assertEquals(state.name, expected.name, dao.getReadingEventsForItem(item.id).single().syncState)
            assertEquals(state.name, expected.name, dao.getJournalEntry(item.id)?.syncState)
            assertEquals(state.name, expected.name, dao.getReadingSessionsForItem(item.id).single().syncState)
        }
    }

    @Test
    fun `discard clears only the chosen book and no upload returns on restart or cache refresh`() = runTest {
        val reader = openReader()
        val shown = reader.seed(book)
        val orbit = book.copy(id = "bookorbit:item:1", sourceType = SourceType.BOOKORBIT)
        val untouched = listOf(other, kavita, orbit).associateWith { reader.seed(it) }
        val clean = session(book).copy(id = "clean", syncState = SyncState.CLEAN).toEntity()
        dao.insertReadingSession(clean)
        val discard = DiscardUnsentReadingUseCase(db, reader, JournalUploadLocks())
        discard(book.id, shown)
        discard(orbit.id, untouched.getValue(orbit))
        assertNull(reader.getProgress(book))
        assertNull(reader.getSession(book))
        reader.flushPendingWrites()

        val restarted = openReader()
        assertNull(restarted.getProgress(book))
        assertNull(restarted.getSession(book))
        assertEquals(listOf(clean), dao.getReadingSessionsForItem(book.id))
        assertEquals(entry(book).copy(syncState = SyncState.CLEAN).toEntity(), dao.getJournalEntry(book.id))
        restarted.assertNothingWaiting()
        untouched.forEach { (item, expected) -> assertEquals(expected, restarted.records(item)) }
        dao.replaceCleanSourceJournalCache(book.sourceType.name, emptyList(), emptyList())
        restarted.assertNothingWaiting()
        assertEquals(listOf(other.id), dao.getDirtyJournalEntryIdsForSource(book.sourceType.name))
        assertEquals(listOf(session(other).id), dao.getDirtyReadingSessionIdsForSource(book.sourceType.name))
    }

    @Test
    fun `a returned book keeps every displayed record`() = runTest {
        val reader = openReader()
        val shown = reader.seed(kavita)
        db.remoteCatalogDao().insertOrReplaceItems(listOf(kavita.toEntity(1L)))
        DiscardUnsentReadingUseCase(db, reader, JournalUploadLocks())(kavita.id, shown)
        assertEquals(shown, reader.records(kavita))
    }

    @Test
    fun `same timestamp edits and new sessions survive while an unchanged session is discarded`() = runTest {
        val reader = openReader()
        val shown = reader.seed(kavita)
        val changed = session(kavita).copy(id = "changed")
        dao.insertReadingSession(changed.toEntity())
        val displayed = shown + changed
        val edited = changed.copy(toPage = 3).toEntity()
        val added = edited.copy(id = "new")
        dao.insertReadingSessions(listOf(edited, added))
        val edit = entry(kavita).copy(reviewText = "Later").toEntity()
        dao.insertJournalEntry(edit)
        reader.saveProgress(kavita, ReaderLocator(LocatorType.PAGE, page = 3), syncState = SyncState.DIRTY, updatedAtEpochMillis = 1L)
        reader.flushPendingWrites()
        DiscardUnsentReadingUseCase(db, reader, JournalUploadLocks())(kavita.id, displayed)
        assertEquals(3, reader.getProgress(kavita)?.page)
        assertEquals(10, reader.getSession(kavita)?.pageCount)
        assertEquals(edit, dao.getJournalEntry(kavita.id))
        assertEquals(setOf(edited, added), dao.getReadingSessionsForItem(kavita.id).toSet())
    }

    @Test
    fun `a pending rating on a synced review loses only its upload`() = runTest {
        val reader = openReader()
        val edit = entry(kavita).copy(remoteEntryId = "review", remoteUpdatedAtEpochMillis = 1L)
        dao.insertJournalEntry(edit.toEntity())
        DiscardUnsentReadingUseCase(db, reader, JournalUploadLocks())(kavita.id, listOf(edit))
        assertEquals(edit.copy(syncState = SyncState.CLEAN).toEntity(), dao.getJournalEntry(kavita.id))
    }

    private fun RoomReaderSessionStore.assertNothingWaiting() {
        val journal = JournalSnapshot(
            sessions = dao.getReadingSessionsForItem(book.id).mapNotNull { it.toDomainOrNull() },
            entries = listOfNotNull(dao.getJournalEntry(book.id)?.toDomainOrNull()),
        )
        val progress = progressByItemIdFlow.value.filterKeys { it == book.id }
        val summary = buildPendingRemoteSyncSummary(progress, journal, listOf(other), emptyMap(), emptyMap(), isCatalogComplete = true)
        assertTrue(summary.goneItems.isEmpty() && !summary.hasPending)
        assertTrue(pendingRemoteArtifactAutoFlushKeys(progress, journal).isEmpty())
    }

    private suspend fun CoroutineScope.openReader() =
        RoomReaderSessionStore(db.readingProgressDao(), db.readerSessionStateDao(), writeScope = this).also { it.hydrate() }

    private suspend fun RoomReaderSessionStore.seed(item: ReadableItem): List<Any> {
        saveProgress(
            item, ReaderLocator(LocatorType.PAGE, page = 2), syncState = SyncState.DIRTY, pageCount = 10, updatedAtEpochMillis = 1L,
        )
        flushPendingWrites()
        dao.insertJournalEntry(entry(item).toEntity())
        dao.insertReadingSession(session(item).toEntity())
        return records(item)
    }

    private fun RoomReaderSessionStore.records(item: ReadableItem) = listOf(
        checkNotNull(getProgress(item)),
        checkNotNull(dao.getJournalEntry(item.id)?.toDomainOrNull()),
        checkNotNull(dao.getReadingSessionsForItem(item.id).single().toDomainOrNull()),
    )

    private fun entry(item: ReadableItem) = ItemJournalEntry(
        item.id, item.sourceType, item.libraryId, item.title, null, item.kind, item.format,
        4, "Review", 1L, 1L, syncState = SyncState.FAILED,
    )

    private fun session(item: ReadableItem) = JournalReadingSession(
        "local:${item.id}", item.id, item.sourceType, item.libraryId, item.title, null, item.kind, item.format,
        JournalMediaType.BOOK, 1L, 2L, 1L, null, null, 1, 2, 10, syncState = SyncState.DIRTY,
    )
}
