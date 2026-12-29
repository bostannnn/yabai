package com.example.unifiedreader

import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.withSeriesGrouping
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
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
    fun fullAndDeltaRootsAndBadgesHaveExplicitMembership() = orbitTest {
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
            val first = "bookorbit:item:1"
            val second = "bookorbit:item:2"
            val third = "bookorbit:item:3"
            val group = "bookorbit:series:9"
            fun verify(grouped: Boolean) {
                val expected = if (grouped) mapOf(group to setOf(first, second), third to setOf(third))
                    else listOf(first, second, third).associateWith { setOf(it) }
                val roots = dao.getGridRootsForSourceType(source.name).associateBy { it.id }
                assertEquals(expected.keys, roots.keys)
                for ((root, ids) in expected) assertEquals(ids, dao.getMemberItemIds(root).toSet())
                if (grouped) assertEquals(2, roots.getValue(group).issueCount)
                val badges = dao.getMemberBadgeProjectionsForRoots(source.name, roots.keys.toList())
                val key = "9".takeIf { grouped }
                assertEquals(mapOf(first to key, second to key, third to null),
                    badges.associate { it.id to it.toDomainOrNull()?.seriesGroupKey() })
            }
            verify(true)
            dao.applySourceCatalogDelta(source.name, stored.libraries, stored.items.mapNotNull { it.withSeriesGrouping(false) })
            verify(false)
            dao.applySourceCatalogDelta(source.name, stored.libraries, stored.items)
            verify(true)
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
    fun sevenZipStaysRemote() = orbitTest {
        connectAndChooseAll()
        val downloads = BookOrbitContentRepository(ApplicationProvider.getApplicationContext(), store, server)
        val seven = orbitItem(3090, 3058, FormatType.CBZ).copy(remoteFileType = "CB7")
        assertEquals(null, downloads.downloadToLocalStorage(seven))
        assertEquals(0, routes.count { it.endsWith("/download") })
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
