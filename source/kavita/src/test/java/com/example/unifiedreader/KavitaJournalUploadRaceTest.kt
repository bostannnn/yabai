package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.kavita.KavitaApi
import com.example.unifiedreader.data.kavita.KavitaChapterInfoDto
import com.example.unifiedreader.data.kavita.KavitaUserReviewDto
import com.example.unifiedreader.data.repository.CatalogJournal
import com.example.unifiedreader.data.repository.FlushPendingRemoteArtifactsUseCase
import com.example.unifiedreader.data.repository.JournalUploadLocks
import com.example.unifiedreader.data.repository.RemoteArtifactFlushRequest
import com.example.unifiedreader.data.repository.RemoteJournalPusherRegistry
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalRepository
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.async
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class KavitaJournalUploadRaceTest {
    private val chapter = kavitaChapterEntry(chapterId = "99", libraryId = "5", seriesId = "12")
    private val review = journalEntry(chapter.item, rating = 8, reviewText = "First review")
    private val release = CompletableDeferred<Unit>()
    private val journal = object : JournalRepository by KavitaRecordingJournalRepository() {
        var reads = 0
        var failFirstSettlement = false
        val readsAtSettlement = mutableListOf<Int>()
        var state = SyncState.DIRTY

        override suspend fun getDirtyJournalEntriesForSource(sourceType: SourceType): List<ItemJournalEntry> {
            reads++
            return if (state == SyncState.CLEAN) emptyList() else listOf(review)
        }

        override suspend fun settleJournalEntryIfCurrent(expected: ItemJournalEntry, syncState: SyncState, remoteReviewNoteId: String?) {
            release.await()
            readsAtSettlement += reads
            if (failFirstSettlement && readsAtSettlement.size == 1) error("Database busy")
            state = syncState
        }
    }

    @Test
    fun `catalog waits for flush settlement and sends no second review`() =
        checkUploadRace(cancelDuringSettlement = false)

    @Test
    fun `cancelling flush settlement does not resend the review`() =
        checkUploadRace(cancelDuringSettlement = true)

    @Test
    fun `flush retries local review settlement before catalog reads again`() {
        journal.failFirstSettlement = true
        checkUploadRace(cancelDuringSettlement = false)
        assertEquals(listOf(1, 1), journal.readsAtSettlement)
    }

    private fun checkUploadRace(cancelDuringSettlement: Boolean) = runTest {
        val fake = FakeKavitaApi(
            libraries = listOf(kavitaLibrary("5")),
            series = listOf(kavitaSeriesEntry(id = "12", libraryId = "5")),
            entriesBySeriesId = mapOf("12" to listOf(chapter)),
        )
        var sends = 0
        val api = object : KavitaApi by fake {
            override suspend fun getChapterInfo(accessToken: String, chapterId: String, includeDimensions: Boolean) =
                KavitaChapterInfoDto(seriesId = 12)

            override suspend fun updateChapterRating(accessToken: String, seriesId: Int, chapterId: Int, rating: Float) = Unit

            override suspend fun updateChapterReview(
                accessToken: String,
                seriesId: Int,
                chapterId: Int,
                body: String?,
            ): KavitaUserReviewDto {
                sends++
                return KavitaUserReviewDto(body = body)
            }
        }
        val factory = KavitaApiFactory { api }
        val locks = JournalUploadLocks()
        val service = KavitaCatalogSyncService(
            factory, RecordingKavitaRemoteCatalogWriter(), journal = CatalogJournal(journal, locks),
            workDispatcher = StandardTestDispatcher(testScheduler),
        )
        val stored = KavitaStoredSession("Kavita", "https://kavita.example", username = "reader",
            accessToken = "test", refreshToken = null, apiKey = null)
        val client = KavitaJournalSessionClientAdapter(factory, FakeKavitaCredentialStore(stored))
        val pushers = listOf(KavitaSourceJournalPusher(client, journal))
        val flush = FlushPendingRemoteArtifactsUseCase(
            FlushPendingSourceProgressUseCase(SourceProgressSyncRegistry(emptyList())),
            RemoteJournalPusherRegistry(pushers), pushers, locks,
        )

        val request = RemoteArtifactFlushRequest(listOf(chapter.item), setOf(RemoteSyncArtifact.JOURNAL_ENTRY))
        val background = async { flush(request) }
        val sync = try {
            testScheduler.runCurrent()
            assertEquals(1, sends)
            val waiting = async {
                service.sync(savedSessionRequest())
            }
            testScheduler.runCurrent()
            assertEquals(1, journal.reads)
            if (cancelDuringSettlement) {
                background.cancel()
                testScheduler.runCurrent()
                assertEquals(1, journal.reads)
            }
            waiting
        } finally {
            release.complete(Unit)
        }
        if (cancelDuringSettlement) {
            background.join()
            assertTrue(background.isCancelled)
        } else {
            assertTrue(background.await().isEmpty())
        }
        assertTrue(sync.await().progressPushFailures.isEmpty())
        assertEquals(SyncState.CLEAN, journal.state)
        assertEquals(2, journal.reads)
        assertEquals(1, sends)
    }
}
