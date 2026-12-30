package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import java.time.Instant
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitLightPullTest {
    @Test
    fun unchangedSixteenThousandUsesOnlyFiveRequestsThroughFastSync() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val old = device.session
            val choice = old.librarySync.copy(lastSyncedAt = 1L)
            device.credentials.save(old.copy(librarySync = choice, canDownload = false))
            val coordinator = AppBookOrbitCoordinator(OrbitLists(device).catalog(), device.credentials, RemoteSourceConnectivityPolicy())
            val source = AppBookOrbitRemoteSource(coordinator, device.credentials)
            val state = RemoteSourceConnectionUiState(orbit).withStoredSession(device.session)
            val ready = source.prepareRefresh(state) as RemoteSourcePreparation.Ready
            device.calls.clear()
            assertEquals(ServerConnectionAction.FastSync, source.libraryRefreshAction)
            val result = ready.executeSync(source.libraryRefreshAction, { error("Cleared covers") }, {})
            val success = result as SourceSyncExecutionResult.Success
            assertFalse(success.hasCatalogChanges)
            assertEquals(16_000, success.itemCount)
            assertEquals(mapOf(FormatType.EPUB to 16_000), success.supportedFormatCounts)
            assertDiscovery(device.calls)
            assertEquals(5, device.calls.size)
            assertEquals(1, device.writer.commits)
            assertTrue(device.session.canDownload)
            assertEquals(choice.ids, device.session.librarySync.ids)
            assertTrue(checkNotNull(device.session.librarySync.lastSyncedAt) > 1L)
            assertEquals(old.librarySync.lastSyncedAt, device.session.changeMarks?.fullSyncAt)
            assertEquals(old.librarySync.lastSyncedAt, success.connection.lastFullSyncAt)
            val restored = RemoteSourceConnectionUiState(orbit).withStoredSession(device.session)
            assertEquals(old.librarySync.lastSyncedAt, restored.lastFullSyncAt)
            device.assertPullOnly()
            assertEquals(old.librarySync.lastSyncedAt, source.refreshedConnectionState(state).lastFullSyncAt)
            // 3.14.0 orders by lastReadAt without returning it. A changed percentage still counts.
            sample.further = true
            device.light()
            assertEquals(9, device.calls.size)
            assertEquals(0.85, device.reader.getProgress(orbitItem(2, 2))?.percent)
            assertEquals(null, device.session.changeMarks?.lastReadAt)
        }
    }

    @Test
    fun newFurtherAndMetadataOnlyCostSeventeenRequestsThenFive() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            device.light()
            assertEquals(5, device.calls.size)
            sample.updates = listOf(16_001, 301)
            sample.further = true
            device.light()
            assertDiscovery(device.calls)
            // Five discovery calls plus detail, sessions, place and attempts for each of three books.
            assertEquals(17, device.calls.size)
            val ids = setOf(16_001, 301, 2)
            for (id in ids) {
                val routes = device.calls.map { it.route }
                assertTrue("GET books/$id" in routes)
                assertTrue("GET books/$id/sessions" in routes)
                assertTrue("GET books/$id/reading-attempts" in routes)
            }
            assertEquals(3, device.calls.count { it.route == "GET reading-progress" })
            val rows = device.writer.rows.items
            assertEquals(16_001, rows.size)
            assertEquals("Sample 301 updated", rows.single { it.remoteId == "301" }.title)
            assertEquals(0.85, device.reader.getProgress(orbitItem(2, 2))?.percent)
            val read = device.rows.snapshot().getValue(2L.localKey())
            assertEquals("35", read.sessions.single().remoteSessionId)
            assertTrue(read.events.any { it.remoteEventId == "302" })
            val newest = Instant.parse(SAMPLE_NEWER).toEpochMilli()
            assertEquals(newest, device.session.changeMarks?.updatedAt)
            assertEquals(null, device.session.changeMarks?.lastReadAt)
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun twoHundredAndOneChangesStopWhenPageOneReachesTheMark() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            sample.updates = (401..601).toList()
            device.light()
            val pages = device.calls.filter { it.route == "POST books/query" }
            assertEquals(listOf(0, 1), pages.filter { it.sortField() == "updatedAt" }.map { it.number() })
            assertEquals(listOf(0), pages.filter { it.sortField() == "lastReadAt" }.map { it.number() })
            assertEquals(201, device.writer.rows.items.count { it.title.endsWith(" updated") })
        }
    }

    @Test
    fun readingPagesUseTheirOwnMarkAndDeduplicateOverlappingUpdates() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            sample.supplyReadTime = true
            device.refresh()
            sample.newReading = (1..201).toList()
            sample.updates = listOf(1)
            device.light()
            val pages = device.calls.filter { it.route == "POST books/query" }
            assertEquals(listOf(0), pages.filter { it.sortField() == "updatedAt" }.map { it.number() })
            assertEquals(listOf(0, 1), pages.filter { it.sortField() == "lastReadAt" }.map { it.number() })
            assertEquals(201, device.calls.count { it.route.endsWith("/sessions") })
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun changedRatingAtTheMarkAndNewHistoryOutsideBothPagesAreReconciledOnce() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            sample.tie = true
            sample.extraRead = true
            device.light()
            assertEquals(7, device.rows.entry(1L.localKey())?.rating)
            assertTrue(device.calls.any { it.route == "GET books/16000/reading-attempts" })
            device.light()
            assertEquals(5, device.calls.size)
        }
    }

    @Test
    fun failedReadingAfterDiscoveryKeepsMarksAndRetriesTheSameChanges() = runTest {
        val sample = OrbitLightSample()
        OrbitReadingDevice(sample::answer).use { device ->
            device.refresh()
            val before = device.session
            sample.updates = listOf(16_001)
            sample.extraRead = true
            sample.fail = true
            assertTrue(runSuspendCatching { device.light() }.isFailure)
            assertEquals(before.changeMarks, device.session.changeMarks)
            assertEquals(before.cardRevisions, device.session.cardRevisions)
            assertEquals(before.librarySync, device.session.librarySync)
            sample.fail = false
            device.light()
            assertTrue(device.calls.any { it.route == "GET books/16001" })
            assertTrue(device.calls.any { it.route == "GET books/16000" })
        }
    }

    @Test
    fun missingMarksRequireExplicitSyncBeforeLightRefresh() = runTest {
        val sample = OrbitLightSample(2)
        OrbitReadingDevice(sample::answer).use { device ->
            val result = device.fastSync() as SourceSyncExecutionResult.Failure
            assertEquals("Use Sync in Settings to update this library.", result.connection.message)
            assertTrue(device.calls.isEmpty())
            device.refresh()
            assertTrue(device.calls.any { it.route == "GET app-info" })
            assertTrue(device.calls.any { it.route == "GET annotations" })
            device.catalog.showSeries(orbitItem().libraryId, true)
            sample.series = true
            sample.updates = listOf(3)
            device.light()
            val item = checkNotNull(device.writer.rows.items.single { it.remoteId == "3" }.toDomainOrNull())
            assertEquals(true, item.remoteSeries?.grouped)
            assertEquals(7L, item.remoteSeries?.id)
            assertTrue(item.seriesCoverUrl != null)
            sample.tie = true
            sample.tiedBook = 3
            device.light()
            assertEquals(9, device.calls.size)
            assertTrue(device.calls.none { it.route == "GET series" })
            assertEquals(item, device.writer.rows.items.single { it.remoteId == "3" }.toDomainOrNull())
        }
    }

    private fun assertDiscovery(calls: List<OrbitCall>) {
        val routes = listOf("GET auth/me", "GET libraries", "POST books/query", "POST books/query", "GET reading-history")
        assertEquals(routes, calls.take(5).map { it.route })
        assertEquals(listOf("updatedAt", "lastReadAt"), calls.subList(2, 4).map { it.sortField() })
        assertTrue(calls.subList(2, 4).all { it.number() == 0 })
        assertFalse("libraryId" in calls[4].query)
        assertTrue("offset=0" in calls[4].query)
    }
}
