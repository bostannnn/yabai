package com.example.unifiedreader.core.database.dao

import androidx.paging.PagingSource
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.applyLibraryFilters
import com.example.unifiedreader.core.model.buildContextualLibraryFilterFacets
import com.example.unifiedreader.core.model.deriveSeriesGrouping
import com.example.unifiedreader.core.model.remoteItemId
import com.example.unifiedreader.core.model.seriesGroupKey
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executor
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.flow.collect
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitPagingTest {
    @Test
    fun changingStatusLeavesEveryStructuralProjectionAndThePlaceAlone() = runBlocking {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val book = item(1, "a", null, "EPUB")
            dao.replaceSourceCatalog(source.name, emptyList(), listOf(book.toEntity(1)))
            val saved = progress(book.id, 100)
            db.readingProgressDao().insertOrReplace(saved)
            for (status in listOf(LibraryReadingStatus.DROPPED, LibraryReadingStatus.ON_HOLD, null)) {
                db.readingStatusDao().setAside(listOf(book.id), status)
                val copies = listOf(
                    dao.getItems().single().toDomainOrNull(),
                    dao.getLibraryItems().single().toDomainOrNull(),
                    dao.getGridRootsForSourceType(source.name).single().toDomainOrNull(),
                    dao.getMemberBadgeProjectionsForRoots(source.name, listOf(book.id)).single().toDomainOrNull(),
                )
                assertTrue(copies.all { it?.remoteFileType == "EPUB" })
                assertEquals(status, db.readingStatusDao().current()[book.id])
                assertEquals(saved, db.readingProgressDao().getAll().single())
            }
        } finally {
            db.close()
        }
    }

    @Test
    fun onlySparseObservationChangesAndRepeatedSyncExecutesNoWrites() = runBlocking {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val book = item(1, "a", null, "EPUB")
            dao.replaceSourceCatalog(source.name, emptyList(), listOf(book.toEntity(1)))
            val signals = Channel<String>(Channel.UNLIMITED)
            val wide = launch { dao.observeLibraryItems().collect { signals.send("wide") } }
            val catalog = launch { dao.observeCatalogRows().collect { signals.send("catalog") } }
            val sparse = launch {
                dao.observeStatusSnapshots().collect { signals.send(it.statuses[book.id]?.name ?: "empty") }
            }
            try {
                withTimeout(5_000) {
                    assertEquals(setOf("wide", "catalog", "empty"), List(3) { signals.receive() }.toSet())
                    recording = true
                    val statuses = CatalogStatuses(mapOf(book.id to LibraryReadingStatus.ON_HOLD))
                    val delta = CatalogDelta(source, emptyList(), emptyList(), statuses = statuses, librariesChanged = false)
                    dao.applyCatalogChanges(delta)
                    assertEquals("ON_HOLD", signals.receive())
                    assertTrue(writes.single().contains("reading_set_aside"))
                    writes.clear()
                    dao.applyCatalogChanges(delta)
                    assertTrue(writes.isEmpty())
                    db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.DROPPED)
                    assertEquals("DROPPED", signals.receive())
                    assertTrue(writes.single().contains("reading_set_aside"))
                    writes.clear()
                    db.readingStatusDao().setAside(listOf(book.id), null)
                    assertEquals("empty", signals.receive())
                    assertTrue(writes.single().contains("reading_set_aside"))
                    assertTrue(signals.tryReceive().isFailure)
                }
            } finally {
                wide.cancelAndJoin()
                catalog.cancelAndJoin()
                sparse.cancelAndJoin()
            }
        } finally {
            db.close()
        }
    }

    @Test
    fun rejectedStatusRollsBackTheBookAndItsRootInTheSameTransaction() {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val book = item(1, "a", null, "EPUB")
            val revision = dao.catalogRevision()
            val invalid = CatalogStatuses(mapOf(book.id to LibraryReadingStatus.FINISHED))
            val delta = CatalogDelta(source, emptyList(), listOf(book.toEntity(1)), statuses = invalid)
            val failure = runCatching { dao.applyCatalogChanges(delta) }.exceptionOrNull()
            assertTrue(failure is IllegalArgumentException)
            assertEquals(revision, dao.catalogRevision())
            assertTrue(dao.getItems().isEmpty())
            assertEquals(0, dao.countGridRoots())
            assertTrue(db.readingStatusDao().current().isEmpty())
        } finally {
            db.close()
        }
    }

    @Test
    fun replacementKeepsSurvivorsAndRealRemovalClearsOverridesAcrossBatches() = runBlocking {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val rows = (1..1100).map { item(it, "a", null, "EPUB").toEntity(1) }
            val statuses = db.readingStatusDao()
            dao.replaceSourceCatalog(source.name, emptyList(), rows)
            statuses.setAside(rows.map { it.id }, LibraryReadingStatus.ON_HOLD)
            assertEquals(rows.size, statuses.current().size)
            dao.replaceSourceCatalog(source.name, emptyList(), rows.drop(1))
            assertEquals(rows.size - 1, statuses.current().size)
            dao.applyCatalogChanges(CatalogDelta(source, emptyList(), emptyList(), setOf(rows.last().id)))
            dao.applyCatalogChanges(CatalogDelta(source, emptyList(), listOf(rows.first(), rows.last())))
            assertEquals(rows.drop(1).dropLast(1).map { it.id }.toSet(), statuses.current().keys)
            statuses.setAside(rows.map { it.id }, null)
            assertTrue(statuses.current().isEmpty())
            val kavita = rows.first().copy(sourceType = SourceType.KAVITA.name)
            dao.insertOrReplaceItems(listOf(kavita))
            statuses.setAside(listOf(kavita.id, "missing"), LibraryReadingStatus.DROPPED)
            assertTrue(statuses.current().isEmpty())
        } finally {
            db.close()
        }
    }

    private var recording = false
    private val writes = CopyOnWriteArrayList<String>()
    private val source = SourceType.BOOKORBIT
    private val queries = CopyOnWriteArrayList<String>()
    private val inserts = AtomicInteger()
    private fun isCatalogWrite(sql: String): Boolean =
        listOf("readable_items", "library_grid_roots", "reading_set_aside", "libraries").any { it in sql } &&
            listOf("INSERT", "UPDATE", "DELETE").any { sql.startsWith(it) }

    private fun database() = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().setQueryExecutor(Executor { it.run() }).setQueryCallback(
        { sql, _ ->
            if (recording && (READABLE_ITEM_LIBRARY_SELECT in sql || isCatalogWrite(sql))) writes += sql
            if (sql.startsWith("INSERT") && "readable_items" in sql) inserts.incrementAndGet()
            if (sql.contains("SELECT id, libraryId, remoteFileType") || sql.startsWith("DELETE FROM library_grid_roots")) queries += sql
        },
        Executor { it.run() },
    ).build()

    @Test
    fun catalogStatusesLeaveRawTypesSeriesAndNullsAlone() {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val book = item(1, "a", null, "EPUB")
            val comic = item(2, "a", 9, "CBZ")
            val missing = item(3, "a", null, "PDF").copy(remoteFileType = null)
            val rows = listOf(book, comic, missing).map { it.toEntity(1) }
            dao.replaceSourceCatalog(source.name, emptyList(), rows)
            queries.clear()
            assertTrue(inserts.getAndSet(0) > 0)
            for (status in listOf(LibraryReadingStatus.ON_HOLD, LibraryReadingStatus.DROPPED, null)) {
                val changes = CatalogStatuses(rows.associate { it.id to status })
                dao.applyCatalogChanges(CatalogDelta(source, emptyList(), emptyList(), statuses = changes, librariesChanged = false))
                assertEquals(rows, dao.getItems())
                assertEquals(rows.associate { it.id to status }.filterValues { it != null }, db.readingStatusDao().current())
                val roots = dao.getGridRootsForSourceType(source.name).associateBy { it.id }
                assertEquals(book.remoteFileType, roots.getValue(book.id).remoteFileType)
                assertEquals(missing.remoteFileType, roots.getValue(missing.id).remoteFileType)
            }
            assertTrue(queries.isEmpty())
            assertEquals(0, inserts.get())
        } finally {
            db.close()
        }
    }

    @Test
    fun structuralWriteKeepsTheStatusAtCommitEvenForAReorderedSibling() = runBlocking {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val book = item(1, "a", 9, "CBZ")
            dao.replaceSourceCatalog(source.name, emptyList(), listOf(book.toEntity(1)))
            val moved = book.copy(remoteSeries = checkNotNull(book.remoteSeries).copy(serverOrder = 7))
            db.readingStatusDao().setAside(listOf(book.id), LibraryReadingStatus.DROPPED)
            dao.applyCatalogChanges(CatalogDelta(source, emptyList(), listOf(moved.toEntity(2))))
            assertEquals(LibraryReadingStatus.DROPPED, db.readingStatusDao().current()[book.id])
            assertEquals("CBZ|series1|9|1.0|7|true", dao.getItems().single().remoteFileType)
        } finally {
            db.close()
        }
    }

    private fun item(id: Int, library: String, series: Long?, type: String): ReadableItem {
        val format = if (type == "CB7") FormatType.CBZ else FormatType.valueOf(type)
        return ReadableItem(
            source.remoteItemId(id.toString()), source, library, title = "Sample $id", format = format,
            remoteFileType = type, remoteFileId = id.toString(),
            remoteSeries = series?.let { RemoteSeries(it, id.toDouble(), grouped = true) },
            comicMetadata = series?.let { ComicMetadata(series = "Group", issueNumber = id.toString()) },
        )
    }

    @Test
    fun globalRootsKeepEveryLibraryAndFormatThroughRegrouping() = runBlocking {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val one = item(1, "a", 9, "CBZ")
            val two = item(2, "b", 9, "CBR")
            val three = item(3, "b", 9, "CB7")
            val other = item(4, "a", 10, "CBZ")
            val book = item(5, "a", null, "EPUB")
            val all = listOf(one, two, three, other, book)
            val group = "bookorbit:series:9"
            val sibling = "bookorbit:series:10"
            val name = source.name
            dao.replaceSourceCatalog(name, emptyList(), all.map { it.toEntity(1) })
            db.readingProgressDao().insertOrReplace(progress(one.id, 100))

            suspend fun verify(grouped: Boolean) {
                val expected = if (grouped) setOf(group, sibling, book.id) else setOf(group, sibling, two.id, three.id, book.id)
                val members = if (grouped) setOf(one.id, two.id, three.id) else setOf(one.id)
                val raw = dao.getLibraryItemsForSourceType(name).map { checkNotNull(it.toDomainOrNull()) }
                val roots = deriveSeriesGrouping(source, raw).rootItems
                suspend fun checkFilter(filter: LibraryFilterState, ids: Set<String>) {
                    val sql = dao.buildFilteredGridRootsQuery(name, LibrarySortMode.TITLE, filter)
                    val page = dao.pagingGridRootsFiltered(sql).load(
                        PagingSource.LoadParams.Refresh(key = null, loadSize = 10, placeholdersEnabled = false),
                    )
                    val rows = (page as PagingSource.LoadResult.Page).data
                    assertEquals(ids.size, rows.size)
                    assertEquals(ids, rows.map { it.id }.toSet())
                    assertEquals(ids, applyLibraryFilters(roots, filter).map { it.id }.toSet())
                }
                checkFilter(LibraryFilterState(), expected)
                checkFilter(LibraryFilterState(libraries = setOf("b")), if (grouped) setOf(group) else setOf(two.id, three.id))
                checkFilter(LibraryFilterState(formats = setOf(FormatType.CBR)), setOf(if (grouped) group else two.id))
                checkFilter(LibraryFilterState(formats = setOf(FormatType.EPUB)), setOf(book.id))
                checkFilter(LibraryFilterState(libraries = setOf("a"), formats = setOf(FormatType.CBR)),
                    if (grouped) setOf(group) else emptySet())
                assertEquals(setOf("a", "b"), dao.getDistinctFacetValues(name, "LIBRARY").toSet())
                assertEquals(setOf("CBZ", "CBR", "EPUB"), dao.getDistinctFacetValues(name, "FORMAT").toSet())
                checkFilter(LibraryFilterState(libraries = setOf("a")), setOf(group, sibling, book.id))
                checkFilter(LibraryFilterState(formats = setOf(FormatType.CBZ)),
                    if (grouped) setOf(group, sibling) else setOf(group, sibling, three.id))
                val counts = buildContextualLibraryFilterFacets(roots, LibraryFilterState()).counts
                assertEquals(expected.size, counts.views[LibraryView.All])
                assertEquals(3, counts.views[LibraryView.Library("a")])
                assertEquals(if (grouped) 1 else 2, counts.views[LibraryView.Library("b")])
                assertEquals(if (grouped) 2 else 3, counts.formats[FormatType.CBZ])
                assertEquals(1, counts.formats[FormatType.CBR])
                assertEquals(members, dao.getMemberItemIds(group).toSet())
                assertEquals(members, dao.getShelvesInputItems(name).map { it.id }.toSet())
                val badges = dao.getMemberBadgeProjectionsForRoots(name, listOf(group))
                assertEquals(members, badges.map { it.id }.toSet())
                assertTrue(badges.all { it.toDomainOrNull()?.seriesGroupKey() == "9" })
                if (grouped) assertEquals("CB7", badges.single { it.id == three.id }.toDomainOrNull()?.remoteFileType)
            }
            verify(true)
            dao.regroupLibrary(name, "b", false)
            verify(false)
            dao.regroupLibrary(name, "b", true)
            verify(true)
        } finally {
            db.close()
        }
    }

    @Test
    fun regroupFourThousandFilesReadsOneSnapshotAndDeletesOnce() {
        val db = database()
        try {
            val dao = db.remoteCatalogDao()
            val files = (1..4000).map { item(it, if (it % 2 == 0) "a" else "b", 9, "CBZ").toEntity(1) }
            dao.replaceSourceCatalog(source.name, emptyList(), files)
            queries.clear()
            dao.regroupLibrary(source.name, "a", false)
            assertEquals(1, queries.count { it.startsWith("SELECT") })
            val delete = queries.single { it.startsWith("DELETE") }
            assertTrue(delete.contains("sourceType = ? AND libraryId IN ("))
            db.openHelper.readableDatabase.query(
                "EXPLAIN QUERY PLAN DELETE FROM library_grid_roots WHERE sourceType = ? AND libraryId IN (?, ?)",
                arrayOf(source.name, "a", "b"),
            ).use { plan ->
                assertTrue(plan.moveToFirst())
                assertTrue(plan.getString(3).contains("INDEX"))
            }
            assertEquals(2000, dao.getMemberItemIds("bookorbit:series:9").size)
            assertEquals(2001, dao.getGridRootsForSourceType(source.name).size)
        } finally {
            db.close()
        }
    }

    private fun progress(
        itemId: String,
        updatedAt: Long,
    ): ReadingProgressEntity = ReadingProgressEntity(
        itemId = itemId,
        locatorType = "PERCENT",
        page = null,
        cfi = null,
        percent = 0.5,
        isFinished = false,
        isExplicitUnreadReset = false,
        syncState = "CLEAN",
        updatedAtEpochMillis = updatedAt,
    )
}
