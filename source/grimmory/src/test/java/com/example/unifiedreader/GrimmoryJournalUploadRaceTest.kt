package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.grimmory.GrimmoryApi
import com.example.unifiedreader.data.grimmory.GrimmoryBookCatalogEntry
import com.example.unifiedreader.data.grimmory.GrimmoryReadingSessionRequest
import com.example.unifiedreader.data.repository.CatalogJournal
import com.example.unifiedreader.data.repository.FlushPendingRemoteArtifactsUseCase
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.data.repository.RemoteArtifactFlushRequest
import com.example.unifiedreader.data.repository.RemoteJournalPusherRegistry
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalRepository
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class GrimmoryJournalUploadRaceTest {
    private val item = grimmoryItem("42")
    private val session = JournalReadingSession(
        id = "reading", itemId = item.id, sourceType = item.sourceType, libraryId = item.libraryId,
        itemTitle = item.title, coverUrl = null, itemKind = item.kind, format = item.format,
        mediaType = JournalMediaType.BOOK, startedAtEpochMillis = 0L, endedAtEpochMillis = 1_000L,
        durationMillis = 1_000L, fromPercent = null, toPercent = null, fromPage = null, toPage = null,
        pageCount = null, syncState = SyncState.DIRTY,
    )
    private val release = CompletableDeferred<Unit>()
    private val journal = object : JournalRepository by GrimmoryRecordingJournalRepository() {
        var reads = 0
        var failFirstSettlement = false
        val readsAtSettlement = mutableListOf<Int>()
        var state = SyncState.DIRTY

        override suspend fun getDirtyReadingSessionsForSource(sourceType: SourceType): List<JournalReadingSession> {
            reads++
            return if (state == SyncState.CLEAN) emptyList() else listOf(session)
        }

        override suspend fun markReadingSessionSyncState(sessionId: String, syncState: SyncState) {
            release.await()
            readsAtSettlement += reads
            if (failFirstSettlement && readsAtSettlement.size == 1) error("Database busy")
            state = syncState
        }
    }

    @Test
    fun `flush waits for catalog settlement and sends no second reading session`() =
        checkUploadRace(cancelDuringSettlement = false)

    @Test
    fun `cancelling catalog settlement does not resend the reading session`() =
        checkUploadRace(cancelDuringSettlement = true)

    @Test
    fun `catalog retries local reading session settlement before flush reads again`() {
        journal.failFirstSettlement = true
        checkUploadRace(cancelDuringSettlement = false)
        assertEquals(listOf(1, 1), journal.readsAtSettlement)
    }

    private fun checkUploadRace(cancelDuringSettlement: Boolean) = runTest {
        val fake = FakeGrimmoryApi(listOf(grimmoryLibrary("books")), listOf(GrimmoryBookCatalogEntry(item, null)))
        var sends = 0
        val api = object : GrimmoryApi by fake {
            override suspend fun createReadingSession(accessToken: String, session: GrimmoryReadingSessionRequest) {
                sends++
            }
        }
        val factory = GrimmoryApiFactory { api }
        val locks = JournalUploadLocks()
        val service = GrimmoryCatalogSyncService(
            factory, RecordingRemoteCatalogWriter(), journal = CatalogJournal(journal, locks),
            workDispatcher = StandardTestDispatcher(testScheduler),
        )
        val stored = GrimmoryStoredSession("Books", "https://books.example", username = "reader",
            accessToken = "test", refreshToken = "refresh")
        val client = GrimmoryJournalSessionClientAdapter(factory, FakeGrimmoryCredentialStore(stored))
        val pushers = listOf(GrimmorySourceJournalPusher(client, journal))
        val flush = FlushPendingRemoteArtifactsUseCase(
            FlushPendingSourceProgressUseCase(SourceProgressSyncRegistry(emptyList())),
            RemoteJournalPusherRegistry(pushers), pushers, locks,
        )

        val sync = async {
            service.sync(GrimmoryCatalogSyncRequest(
                stored.displayName, stored.baseUrl, username = stored.username, accessToken = stored.accessToken,
            ))
        }
        val background = try {
            testScheduler.runCurrent()
            assertEquals(1, sends)
            val waiting = async {
                flush(RemoteArtifactFlushRequest(listOf(item), setOf(RemoteSyncArtifact.READING_SESSION)))
            }
            testScheduler.runCurrent()
            assertEquals(1, journal.reads)
            if (cancelDuringSettlement) {
                sync.cancel()
                testScheduler.runCurrent()
                assertEquals(1, journal.reads)
            }
            waiting
        } finally {
            release.complete(Unit)
        }
        if (cancelDuringSettlement) {
            sync.join()
            assertTrue(sync.isCancelled)
        } else {
            assertTrue(sync.await().progressPushFailures.isEmpty())
        }
        assertTrue(background.await().isEmpty())
        assertEquals(SyncState.CLEAN, journal.state)
        assertEquals(2, journal.reads)
        assertEquals(1, sends)
    }
}
