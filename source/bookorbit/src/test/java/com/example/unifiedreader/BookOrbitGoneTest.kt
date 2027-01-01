package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.bookorbit.BookOrbitReadingProgress
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.HighlightPassage
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.settings.UploadRecord
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSessionInput
import com.example.unifiedreader.journal.toJournalEntry
import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitGoneTest {
    @Test
    fun goneChoicesCheckEveryPositionAndStoredJournalState() = runTest {
        for (keep in listOf(true, false)) {
            OrbitReadingDevice { throw OrbitHttpFailure(HttpStatusCode.NotFound) }.use { device ->
                val books = SyncState.entries.associateWith { orbitItem(it.ordinal.toLong() + 1) }
                device.credentials.save(device.session.copy(goneItems = books.values.map { it.id }.toSet()))
                for ((state, item) in books) device.seedReading(item, state)
                val before = device.rows.snapshot()
                val candidates = device.reader.pendingIds(device.rows)
                device.actions().resolve(device.session, device.records(), keep)
                val after = device.rows.snapshot()
                for ((state, item) in books) {
                    val pending = state in setOf(SyncState.DIRTY, SyncState.FAILED)
                    assertEquals(state.name, pending, state.waitingForOrbit)
                    assertEquals(state.name, pending, before.getValue(item.id).pending)
                    assertEquals(state.name, pending || state == SyncState.CLEAN, item.id in candidates)
                    val expected = if (pending) SyncState.LOCAL_ONLY.takeIf { keep } else state
                    assertEquals(state.name, expected, device.reader.getProgress(item)?.syncState)
                    assertEquals(state.name, expected, after[item.id]?.entry?.syncState)
                    assertEquals(state.name, expected, after[item.id]?.sessions?.single()?.syncState)
                    assertEquals(state.name, expected, after[item.id]?.events?.single()?.syncState)
                }
            }
        }
    }

    private suspend fun OrbitReadingDevice.seedReading(item: ReadableItem, state: SyncState) {
        reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.6, syncState = state))
        journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 15_000, syncState = state))
        val event = JournalReadingEvent(
            "event:${item.id}", item.id, item.sourceType, item.libraryId, item.title, null, item.kind, item.format,
            JournalReadingEventType.FINISHED, 0.0, 1.0, null, null, null, 123L, syncState = state,
        )
        rows.write {
            insertJournalEntry(item.toJournalEntry(7, "Sample review", 123L, 123L).copy(syncState = state).toEntity())
            insertReadingEvent(event.toEntity())
        }
    }

    @Test
    fun unlinkedCleanReadingNeedsConfirmationBeforeItBecomesPending() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val item = orbitItem()
            device.seedReading(item, SyncState.CLEAN)
            device.rows.removeGone(emptySet(), emptySet())
            assertEquals(SyncState.CLEAN, device.rows.entry(item.id)?.syncState)
            device.rows.removeGone(emptySet(), setOf(item.id))
            val journal = device.rows.snapshot().getValue(item.id)
            assertEquals(SyncState.DIRTY, journal.entry?.syncState)
            assertEquals(SyncState.DIRTY, journal.events.single().syncState)
            assertEquals(SyncState.DIRTY, journal.sessions.single().syncState)
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
        }
    }

    @Test
    fun highlightsAlsoWaitWhileSyncing() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val store = device.store()
            val passage = HighlightPassage("{}", "Sample", 0.1, cfi = "epubcfi(/6/2!/4/2,/1:0,/1:6)")
            store.add(store.bind(AnnotationItem(orbitItem())), passage, AnnotationColor.Blue)
            val mark = device.marks().single()
            for (state in SyncState.entries) {
                val expected = state in setOf(SyncState.DIRTY, SyncState.FAILED, SyncState.SYNCING)
                assertEquals(state.name, expected, mark.copy(syncState = state.name).waitingHighlight)
            }
        }
    }

    @Test
    fun positionAcknowledgedWhileFetchingIsClearedForAVanishedBook() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val item = orbitItem(1)
            val position = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.6, syncState = SyncState.DIRTY)
            device.reader.put(position)
            OrbitCatalogPositions(device.reader).use { store ->
                device.reader.put(position.copy(syncState = SyncState.CLEAN))
                commitThenClearProgress(setOf(item.id), store) {}
            }
            assertNull(device.reader.getProgress(item))
        }
    }

    @Test
    fun aMergeCannotRemoveAnInFlightPositionOrSettleAMissingReview() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val item = orbitItem(1)
            val position = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.6, syncState = SyncState.SYNCING)
            device.reader.put(position)
            device.journal.saveJournalEntry(item, 7, "Unsent")
            OrbitCatalogPositions(device.reader).use { store ->
                store.moves = mapOf(item.id to orbitItem(2))
                commitThenClearProgress(setOf(item.id), store) {}
            }
            device.rows.removeGone(emptySet(), setOf(item.id))
            assertEquals(position, device.reader.getProgress(item))
            assertEquals(SyncState.DIRTY, device.rows.entry(item.id)?.syncState)
        }
    }

    @Test
    fun keepAndDiscardOnlyAffectConfirmedMissingBooksForThisOwner() = runTest {
        OrbitReadingDevice { throw OrbitHttpFailure(HttpStatusCode.NotFound) }.use { device ->
            val keep = orbitItem(1)
            val discard = orbitItem(2)
            val hidden = orbitItem(3)
            for (item in listOf(keep, discard, hidden)) {
                device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.3, syncState = SyncState.DIRTY))
                device.journal.saveJournalEntry(item, 7, "Sample review")
                device.journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 15_000, syncState = SyncState.DIRTY))
            }
            val session = device.session.copy(goneItems = setOf(keep.id, discard.id))
            device.credentials.save(session)
            val actions = device.actions()
            val records = device.records()
            actions.resolve(session.copy(userId = 2L), records, keep = false)
            assertEquals(SyncState.DIRTY, device.rows.entry(keep.id)?.syncState)
            assertEquals(SyncState.DIRTY, device.reader.getProgress(keep)?.syncState)
            actions.resolve(session, records.filter { it.itemId == keep.id }, keep = true)
            actions.resolve(session, records.filter { it.itemId != keep.id }, keep = false)
            device.rows.removeGone(emptySet(), emptySet())
            val rows = device.rows.snapshot()
            assertEquals(SyncState.LOCAL_ONLY, device.reader.getProgress(keep)?.syncState)
            assertEquals(SyncState.LOCAL_ONLY, rows[keep.id]?.entry?.syncState)
            assertEquals(SyncState.LOCAL_ONLY, rows[keep.id]?.sessions?.single()?.syncState)
            assertNull(device.reader.getProgress(discard))
            assertNull(rows[discard.id])
            assertEquals(SyncState.DIRTY, rows[hidden.id]?.entry?.syncState)
            assertEquals(SyncState.DIRTY, device.reader.getProgress(hidden)?.syncState)
        }
    }

    private fun OrbitReadingDevice.actions() =
        BookOrbitGoneUploads(rows, reader, JournalUploadLocks(), credentials, server, catalog)

    private suspend fun OrbitReadingDevice.records() = buildList {
        reader.progressByItemIdFlow.value.forEach { (id, value) -> add(UploadRecord(id, value)) }
        rows.snapshot().forEach { (id, journal) ->
            journal.entry?.let { add(UploadRecord(id, it)) }
            journal.sessions.forEach { add(UploadRecord(id, it)) }
            journal.events.forEach { add(UploadRecord(id, it)) }
        }
    }

    @Test
    fun changedAndNewRecordsSurviveBothChoices() = runTest {
        for (keep in listOf(false, true)) OrbitReadingDevice { throw OrbitHttpFailure(HttpStatusCode.NotFound) }.use { device ->
            val item = orbitItem()
            device.credentials.save(device.session.copy(goneItems = setOf(item.id)))
            val turn = ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.6, syncState = SyncState.DIRTY)
            device.reader.put(turn)
            device.journal.saveJournalEntry(item, 7, "Sample review")
            val shown = device.records()
            device.reader.put(turn.copy(percent = 0.7))
            device.journal.saveJournalEntry(item, 8, "Sample edit")
            device.journal.recordReadingSession(JournalReadingSessionInput(item, 1000, 15_000, syncState = SyncState.DIRTY))
            val current = device.records()
            assertTrue(device.actions().resolve(device.session, shown, keep))
            assertEquals(current, device.records())
        }
    }

    @Test
    fun discardRechecksAndUploadsWhenBookReturns() = runTest {
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET app-info" -> """{"version":"3.14.0"}"""
                "GET auth/me" -> fixture("auth-me")
                "GET libraries" -> fixture("libraries")
                "POST books/query" -> page(0, 1, card(2351))
                "GET books/2351" -> """{"id":2351}"""
                "PUT reading-progress" -> call.savedProgress()
                "GET reading-progress", "GET user-statistics/session-timeline" -> """{"items":[]}"""
                "GET reading-history" -> """{"items":[],"total":0}"""
                else -> error(call.route)
            }
        }.use { device ->
            val item = orbitItem(file = 3058)
            device.credentials.save(device.session.copy(goneItems = setOf(item.id)))
            device.reader.put(ReaderProgressSnapshot(item.id, LocatorType.PERCENT, percent = 0.6, syncState = SyncState.DIRTY))
            device.actions().resolve(device.session, device.records(), keep = false)
            assertTrue(device.session.goneItems.isEmpty())
            assertEquals(SyncState.CLEAN, device.reader.getProgress(item)?.syncState)
            assertEquals(1, device.calls.count { it.route == "PUT reading-progress" })
        }
    }

    @Test
    fun returningBookDoesNotReplaceReadingKeptOnDevice() = runTest {
        OrbitReadingDevice { error(it.route) }.use { device ->
            val item = orbitItem()
            val kept = ReaderProgressSnapshot(
                item.id, LocatorType.PERCENT, percent = 0.6, syncState = SyncState.LOCAL_ONLY, updatedAtEpochMillis = 1L,
            )
            device.reader.put(kept)
            device.reader.progressStoreForPull().use { store ->
                val remote = BookOrbitReadingProgress(item.fileId, 20.0, "2026-01-01T00:00:00Z")
                store.acceptOrbitPosition(item, null, remote)
            }
            assertEquals(kept, device.reader.getProgress(item))
        }
    }
}
