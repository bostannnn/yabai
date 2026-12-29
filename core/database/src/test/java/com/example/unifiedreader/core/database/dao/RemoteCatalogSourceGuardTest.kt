package com.example.unifiedreader.core.database.dao

import androidx.paging.PagingSource
import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.LibraryGridRootEntity
import com.example.unifiedreader.core.database.entity.LibraryMemberBadgeProjection
import com.example.unifiedreader.core.database.entity.LibraryRootMemberEntity
import com.example.unifiedreader.core.database.entity.ReadingProgressEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.database.entity.toGridRootEntity
import com.example.unifiedreader.core.database.entity.toRemoteLibraryCacheEntity
import com.example.unifiedreader.core.database.entity.toRootFacetEntities
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.LibraryContentType
import com.example.unifiedreader.core.model.LibraryFacetDimension
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class RemoteCatalogSourceGuardTest {
    private lateinit var database: UnifiedReaderDatabase
    private lateinit var dao: RemoteCatalogDao

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(),
            UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        dao = database.remoteCatalogDao()
    }

    @After
    fun tearDown() {
        database.close()
    }

    @Test
    fun `SQL allowlist contains exactly the known enum names`() {
        val sqlNames = Regex("'([^']+)'").findAll(KNOWN_CATALOG_SOURCE_TYPES_SQL).map { it.groupValues[1] }.toSet()
        assertEquals(SourceType.entries.map { it.name }.toSet(), sqlNames)
    }

    @Test
    fun `a stored STUMP row is hidden without being relabelled or deleted`() = runBlocking {
        val removedSource = "STUMP"
        seed(removedSource)
        SourceType.entries.forEach { seed(it.name) }

        val storedItems = dao.getItemsForSourceType(removedSource)
        assertEquals(3, storedItems.size)
        assertTrue(storedItems.all { it.sourceType == removedSource })
        assertTrue(storedItems.all { it.toDomainOrNull() == null })
        val storedLibraries = dao.getCachedLibraries(removedSource, "url", "user")
        assertEquals(1, storedLibraries.size)
        assertEquals(removedSource, storedLibraries.single().sourceType)
        assertNull(storedLibraries.single().toDomainOrNull())
        assertEquals(SourceType.entries.size * 3, dao.countGridRoots())
        assertEquals(
            SourceType.entries.map { library(it.name) }.toSet(),
            dao.observeLibraries().first().mapNotNull { it.toDomainOrNull() }.toSet(),
        )
        assertEquals(
            SourceType.entries.flatMap { source -> (1..3).map { item(source.name, it) } }.toSet(),
            dao.observeLibraryItems().first().mapNotNull { it.toDomainOrNull() }.toSet(),
        )
        SourceType.entries.forEach { source ->
            assertPages(dao.pagingGridRootsByTitle(source.name), (1..3).map { item(source.name, it) })
        }
    }

    @Test
    fun `all six mappers reject unknown source strings and preserve every known source`() {
        SourceType.entries.forEach { source ->
            val library = library(source.name)
            val item = item(source.name, 1)
            seed(source.name)
            assertEquals(library, library.toEntity().toDomainOrNull())
            assertEquals(library, library.toRemoteLibraryCacheEntity("url", "user").toDomainOrNull())
            assertEquals(item, item.toEntity(123L).toDomainOrNull())
            assertEquals(item, dao.getLibraryItemById(item.id)?.toDomainOrNull())
            assertEquals(item, item.toGridRootEntity().toDomainOrNull())
            assertEquals(badgeItem(item), badge(item).toDomainOrNull())
        }
        val library = library(UNKNOWN)
        val item = item(UNKNOWN, 1)
        seed(UNKNOWN)
        assertNull(library.toEntity().copy(sourceType = UNKNOWN).toDomainOrNull())
        assertNull(library.toRemoteLibraryCacheEntity("url", "user").copy(sourceType = UNKNOWN).toDomainOrNull())
        assertNull(item.toEntity(123L).copy(sourceType = UNKNOWN).toDomainOrNull())
        assertNull(dao.getLibraryItemById(item.id)?.toDomainOrNull())
        assertNull(item.toGridRootEntity().copy(sourceType = UNKNOWN).toDomainOrNull())
        assertNull(badge(item).copy(sourceType = UNKNOWN).toDomainOrNull())
    }

    @Test
    fun `other enum defaults still apply to known sources`() {
        val library = library(SourceType.KAVITA.name)
        val expectedLibrary = library.copy(contentType = LibraryContentType.UNKNOWN)
        assertEquals(expectedLibrary, library.toEntity().copy(contentType = "FUTURE").toDomainOrNull())
        assertEquals(expectedLibrary, library.toRemoteLibraryCacheEntity("url", "user")
            .copy(contentType = "FUTURE").toDomainOrNull())
        val item = item(SourceType.KAVITA.name, 1)
        val entity = item.toEntity(123L).copy(format = "FUTURE", kind = "FUTURE")
        dao.insertOrReplaceItems(listOf(entity))
        assertEquals(item, entity.toDomainOrNull())
        assertEquals(item, dao.getLibraryItemById(item.id)?.toDomainOrNull())
        assertEquals(item, item.toGridRootEntity().copy(format = "FUTURE", kind = "FUTURE").toDomainOrNull())
        assertEquals(badgeItem(item), badge(item).copy(format = "FUTURE", kind = "FUTURE").toDomainOrNull())
    }

    @Test
    fun `catalog lists and cache drop unknown rows at mapping including observed lists and id lookups`() = runBlocking {
        seed(UNKNOWN)
        SourceType.entries.forEach { seed(it.name) }
        val libraries = SourceType.entries.map { library(it.name) }.toSet()
        val items = SourceType.entries.flatMap { source -> (1..3).map { item(source.name, it) } }.toSet()
        assertEquals(libraries, dao.getLibraries().mapNotNull { it.toDomainOrNull() }.toSet())
        assertEquals(libraries, dao.observeLibraries().first().mapNotNull { it.toDomainOrNull() }.toSet())
        assertEquals(items, dao.getItems().mapNotNull { it.toDomainOrNull() }.toSet())
        assertEquals(items, dao.observeItems().first().mapNotNull { it.toDomainOrNull() }.toSet())
        assertEquals(items, dao.getLibraryItems().mapNotNull { it.toDomainOrNull() }.toSet())
        assertEquals(items, dao.observeLibraryItems().first().mapNotNull { it.toDomainOrNull() }.toSet())
        val allIds = items.map { it.id } + item(UNKNOWN, 1).id
        assertEquals(items, dao.getLibraryItemsByIds(allIds).mapNotNull { it.toDomainOrNull() }.toSet())
        assertTrue(dao.getItemsForSourceType(UNKNOWN).mapNotNull { it.toDomainOrNull() }.isEmpty())
        assertTrue(dao.getLibraryItemsForSourceType(UNKNOWN).mapNotNull { it.toDomainOrNull() }.isEmpty())
        assertTrue(dao.getCachedLibraries(UNKNOWN, "url", "user").mapNotNull { it.toDomainOrNull() }.isEmpty())
        SourceType.entries.forEach { source ->
            assertEquals(
                listOf(library(source.name)),
                dao.getCachedLibraries(source.name, "url", "user").mapNotNull { it.toDomainOrNull() },
            )
        }
    }

    @Test
    fun `unknown roots never reach a known source's pages counts badges shelves or facets`() = runBlocking {
        // The per-source queries are only ever called with a SourceType name, so the guard that matters is that
        // a newer build's rows never leak into a known source; the cross-source count leaves them out in SQL.
        seed(UNKNOWN)
        SourceType.entries.forEach { seed(it.name) }
        assertEquals(SourceType.entries.size * 3, dao.countGridRoots())
        SourceType.entries.map { it.name }.forEach { source ->
            val expected = (1..3).map { item(source, it) }
            val ids = expected.map { it.id }
            assertEquals(expected, dao.getGridRootsForSourceType(source).map { checkNotNull(it.toDomainOrNull()) })
            assertEquals(ids.take(2), dao.getGridRootIdsByTitle(source, 2))
            assertEquals(ids.take(2), dao.getGridRootIdsByDateAdded(source, 2))
            assertEquals(ids.take(2), dao.getGridRootIdsByLastRead(source, 2))
            val buckets = listOf(
                dao.observeTitleAlphabetBuckets(source).first(),
                dao.observeAuthorAlphabetBuckets(source).first(),
                dao.observeSeriesAlphabetBuckets(source).first(),
            )
            buckets.forEach { assertEquals(expected.size, it.sumOf { bucket -> bucket.count }) }
            val rootIds = (1..3).map { item(source, it).id }
            assertEquals(expected.map(::badgeItem), dao.getMemberBadgeProjectionsForRoots(source, rootIds)
                .map { checkNotNull(it.toDomainOrNull()) }.sortedBy { it.id })
            assertEquals(ids.take(1), dao.getShelvesInputItems(source).map { it.id })
            assertEquals(ids.take(1), dao.getMemberItemIds(rootIds.first()))
            assertEquals(listOf("EPUB"), dao.getDistinctFacetValues(source, LibraryFacetDimension.FORMAT.name))
            val pagingSources = listOf(
                dao.pagingGridRootsByTitle(source),
                dao.pagingGridRootsByAuthor(source),
                dao.pagingGridRootsBySeries(source),
                dao.pagingGridRootsByDateAdded(source),
                dao.pagingGridRootsByLastRead(source),
            ) + LibrarySortMode.entries.map { sort ->
                dao.pagingGridRootsFiltered(dao.buildFilteredGridRootsQuery(
                    source, sort, LibraryFilterState(formats = setOf(FormatType.EPUB)),
                ))
            }
            pagingSources.forEach { pagingSource ->
                assertPages(pagingSource, expected)
            }
        }
    }

    @Test
    fun `unknown persisted roots do not suppress the known catalog backfill`() {
        seed(UNKNOWN)
        val knownItem = item(SourceType.GRIMMORY.name, 1)
        dao.insertOrReplaceItems(listOf(knownItem.toEntity(123L)))
        assertEquals(0, dao.countGridRoots())
        dao.rebuildAllGridRootsIfEmpty()
        assertEquals(1, dao.countGridRoots())
        assertEquals(listOf(knownItem.id), dao.getGridRootIdsByTitle(SourceType.GRIMMORY.name, 10))
        // Filtering must not delete data owned by a newer build.
        assertEquals(3, dao.getItemsForSourceType(UNKNOWN).size)
    }

    private fun seed(source: String) {
        dao.insertOrReplaceLibraries(listOf(library(source).toEntity().copy(sourceType = source)))
        dao.insertOrReplaceCachedLibraries(listOf(
            library(source).toRemoteLibraryCacheEntity("url", "user").copy(sourceType = source),
        ))
        (1..3).forEach { index ->
            val item = item(source, index)
            dao.insertOrReplaceItems(listOf(item.toEntity(123L).copy(sourceType = source)))
            dao.insertOrReplaceGridRoots(listOf(item.toGridRootEntity().copy(sourceType = source)))
            dao.insertOrReplaceRootFacets(item.toRootFacetEntities().map { it.copy(sourceType = source) })
            dao.insertOrReplaceRootMembers(listOf(LibraryRootMemberEntity(item.id, item.id, source, item.libraryId)))
        }
        database.readingProgressDao().insertOrReplace(ReadingProgressEntity(
            itemId = item(source, 1).id, locatorType = "PERCENT", page = null, cfi = null, percent = 0.5,
            isFinished = false, isExplicitUnreadReset = false, syncState = "CLEAN", updatedAtEpochMillis = 123L,
        ))
    }
}

private const val UNKNOWN = "FUTURE_SERVER"

private fun library(source: String): Library = Library(
    id = "$source:library", sourceType = SourceType.entries.firstOrNull { it.name == source } ?: SourceType.GRIMMORY,
    title = "$source library", remoteId = "library", contentType = LibraryContentType.BOOKS,
)

private fun item(source: String, index: Int): ReadableItem = ReadableItem(
    id = "$source:item:$index", sourceType = library(source).sourceType, libraryId = library(source).id,
    remoteId = "remote-$index", remoteFileId = "file-$index", remoteFileType = "book",
    title = "Book $index", format = FormatType.EPUB, pageCount = 100,
    coverUrl = "cover", seriesCoverUrl = "series-cover", description = "description", addedAtEpochMillis = 123L,
    bookMetadata = BookMetadata(author = "Author", authors = listOf("Author"), seriesName = "Series"),
)

private fun badgeItem(item: ReadableItem): ReadableItem = ReadableItem(
    id = item.id, sourceType = item.sourceType, libraryId = item.libraryId, remoteId = item.remoteId,
    remoteFileId = item.remoteFileId, remoteFileType = item.remoteFileType, title = item.title,
    format = item.format, kind = item.kind, pageCount = item.pageCount,
)

private fun badge(item: ReadableItem): LibraryMemberBadgeProjection = LibraryMemberBadgeProjection(
    id = item.id, sourceType = item.sourceType.name, libraryId = item.libraryId, remoteId = item.remoteId,
    remoteFileId = item.remoteFileId, remoteFileType = item.remoteFileType, comicSeries = null,
    title = item.title, format = item.format.name, kind = item.kind.name, pageCount = item.pageCount,
)

private suspend fun assertPages(
    pagingSource: PagingSource<Int, LibraryGridRootEntity>,
    expected: List<ReadableItem>,
) {
    val page = pagingSource.load(PagingSource.LoadParams.Refresh(
        key = null, loadSize = 2, placeholdersEnabled = true,
    )) as PagingSource.LoadResult.Page
    assertEquals(expected.take(2), page.data.map { it.toDomainOrNull() })
    assertEquals(0, page.itemsBefore)
    assertEquals(if (expected.isEmpty()) 0 else 1, page.itemsAfter)
    assertNull(page.prevKey)
    assertEquals(if (expected.isEmpty()) null else 2, page.nextKey)
    if (expected.isNotEmpty()) {
        val next = pagingSource.load(PagingSource.LoadParams.Append(
            key = checkNotNull(page.nextKey), loadSize = 2, placeholdersEnabled = true,
        )) as PagingSource.LoadResult.Page
        assertEquals(expected.drop(2), next.data.map { it.toDomainOrNull() })
        assertEquals(2, next.itemsBefore)
        assertEquals(0, next.itemsAfter)
        assertNull(next.nextKey)
    }
}
