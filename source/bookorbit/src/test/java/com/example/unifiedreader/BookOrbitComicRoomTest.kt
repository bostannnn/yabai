package com.example.unifiedreader

import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.withSeriesGrouping
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.deriveGridRootsWithMembers
import com.example.unifiedreader.core.model.seriesGroupKey
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.jsonArray
import kotlinx.serialization.json.jsonObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitComicRoomTest {
    @Test
    fun fullAndDeltaRootsAndBadgeMembersMatchTheSourceIndex() = orbitTest {
        connectAndChooseAll()
        val members = listOf(1, 2).map {
            card(it, 3, "cbz").dropLast(1) + ""","seriesId":9,"seriesName":"Group","seriesIndex":"$it"}"""
        }
        pages += page(0, 3, (members + card(3)).joinToString())
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        OrbitReadingDevice { error("Offline") }.use { device ->
            val dao = device.db.remoteCatalogDao()
            val source = SourceType.BOOKORBIT
            val stored = writer.rows
            dao.replaceSourceCatalog(source.name, stored.libraries, stored.items)
            fun verify(size: Int) {
                val items = dao.getLibraryItemsForSourceType(source.name).map { checkNotNull(it.toDomainOrNull()) }
                val roots = dao.getGridRootsForSourceType(source.name).associate { it.id to it.toDomainOrNull() }
                assertEquals(size, roots.size)
                for ((root, ids) in deriveGridRootsWithMembers(source, items)) {
                    assertEquals(root, roots[root.id])
                    assertEquals(ids.toSet(), dao.getMemberItemIds(root.id).toSet())
                }
                val badges = dao.getMemberBadgeProjectionsForRoots(source.name, roots.keys.toList())
                assertEquals(items.associate { it.id to it.seriesGroupKey() }, badges.associate { it.id to it.toDomainOrNull()?.seriesGroupKey() })
            }
            verify(2)
            dao.applySourceCatalogDelta(source.name, stored.libraries, stored.items.mapNotNull { it.withSeriesGrouping(false) })
            verify(3)
            dao.applySourceCatalogDelta(source.name, stored.libraries, stored.items)
            verify(2)
        }
    }

    @Test
    fun splittingOneLibraryLeavesOtherMembersGrouped() = orbitTest {
        connectAndChooseAll()
        val cards = listOf(3, 4, 4).mapIndexed { index, library ->
            card(index + 1, library, "cbz").dropLast(1) + ""","seriesId":9,"seriesName":"Group","seriesIndex":"$index"}"""
        }
        pages += page(0, cards.size, cards.joinToString())
        assertTrue(sync() is SourceSyncExecutionResult.Success)
        OrbitReadingDevice { error("Offline") }.use { device ->
            val dao = device.db.remoteCatalogDao()
            val source = SourceType.BOOKORBIT.name
            val stored = writer.rows
            val root = "bookorbit:series:9"
            dao.replaceSourceCatalog(source, stored.libraries, stored.items)
            assertEquals(3, dao.getMemberItemIds(root).size)
            val first = stored.items.single { it.id == "bookorbit:item:1" }
            dao.regroupLibrary(source, first.libraryId, false)
            dao.regroupLibrary(source, first.libraryId, false)
            assertEquals(setOf(root, first.id), dao.getGridRootsForSourceType(source).map { it.id }.toSet())
            assertEquals(setOf("bookorbit:item:2", "bookorbit:item:3"), dao.getMemberItemIds(root).toSet())
            dao.regroupLibrary(source, first.libraryId, true)
            assertEquals(3, dao.getMemberItemIds(root).size)
            assertEquals(stored.items.toSet(), dao.getItemsForSourceType(source).toSet())
        }
    }

    @Test
    fun pageZeroIsSentAsZeroAndNewerServerIndexIsRestored() = runTest {
        val issue = orbitItem(5069, 5037, FormatType.CBZ).copy(pageCount = 30)
        val book = orbitItem()
        OrbitReadingDevice { if (it.route == "PUT reading-progress") fixture("reading-progress-write") else "{}" }.use { device ->
            for (item in listOf(book, issue)) {
                device.reader.put(ReaderProgressSnapshot(
                    item.id, LocatorType.PAGE, page = 0, syncState = SyncState.DIRTY, updatedAtEpochMillis = 1L,
                ))
            }
            assertTrue(device.sync.pushPendingProgress(listOf(book, issue)).isEmpty())
            val writes = device.calls.single { it.route == "PUT reading-progress" }.json.getValue("writes").jsonArray
            val comic = writes.single { it.jsonObject["fileId"].toString() == "5037" }.jsonObject
            assertEquals("""{"page":0}""", comic["text"].toString())
            assertEquals(4, device.reader.getProgress(issue)?.page)
        }
    }

    @Test
    fun localArchivesAreAvailableOfflineAndSevenZipStaysRemote() = orbitTest {
        connectAndChooseAll()
        val downloads = BookOrbitContentRepository(ApplicationProvider.getApplicationContext(), store, server)
        for (format in listOf(FormatType.CBZ, FormatType.CBR)) {
            val issue = orbitItem(3090, 3058, format)
            val uri = checkNotNull(downloads.downloadToLocalStorage(issue))
            assertEquals(uri, downloads.storedDocumentUri(issue))
            assertTrue(downloads.deleteStoredDocument(issue))
        }
        val seven = orbitItem(3090, 3058, FormatType.CBZ).copy(remoteFileType = "CB7")
        assertEquals(null, downloads.downloadToLocalStorage(seven))
        assertEquals(2, routes.count { it.endsWith("/download") })
    }

    @Test
    fun streamedCountsAreLazyCachedAndClearedWithPages() = orbitTest {
        connectAndChooseAll()
        val pages = BookOrbitPageSource(store, server, connectivity, CoroutineScope(currentCoroutineContext()))
        val issue = orbitItem(5069, 5037, FormatType.CBZ)
        assertTrue(pages.getPages(issue).isEmpty())
        repeat(2) {
            val specs = pages.observePages(issue).first()
            assertEquals(30, specs.size)
            assertEquals(0, specs.first().pageIndex)
            assertEquals("29", specs.last().id)
        }
        assertEquals(1, routes.count { it == "cbz/files/5037/pages" })
        pages.clear()
        assertTrue(pages.getPages(issue).isEmpty())
    }
}
