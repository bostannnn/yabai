package com.example.unifiedreader.core.database

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.entity.LibraryGridRootEntity
import com.example.unifiedreader.core.database.entity.ReadableItemEntity
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.database.entity.toGridRootEntity
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.ComicMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.RemoteSeries
import com.example.unifiedreader.core.model.SourceType
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class CatalogMetadataDecoderTest {
    private lateinit var database: UnifiedReaderDatabase
    private val item = ReadableItem("id", SourceType.BOOKORBIT, "library", title = "Issue", format = FormatType.CBZ)

    @Before
    fun setUp() {
        database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
    }

    @After
    fun tearDown() {
        database.close()
    }

    @Test
    fun projectionsKeepSharedFieldsAndOnlyTheirOwnExtraColumns() {
        val book = BookMetadata(
            author = "A", authors = listOf("A", "B"), seriesName = "Books", publishers = listOf("Press"),
            genres = listOf("Fantasy"), tags = listOf("Magic"), languages = listOf("English"), moods = listOf("Calm"),
        )
        val comic = ComicMetadata(
            series = "Comics", issueTitle = "Opening", volume = "1", issueNumber = "2",
            writers = listOf("Writer"), pencillers = listOf("Artist"), publishers = listOf("Studio"),
            genres = listOf("Sci-Fi"), tags = listOf("Space"), languages = listOf("French"), locations = listOf("Mars"),
        )
        val full = item.copy(
            remoteId = "remote", remoteFileId = "file", remoteFileType = "CBZ", isLocalImport = true,
            pageCount = 32, coverUrl = "cover", seriesCoverUrl = "series-cover", description = "Summary",
            addedAtEpochMillis = 123L, publishedYear = 2026, bookMetadata = book, comicMetadata = comic,
        )
        val grid = full.copy(
            publishedYear = null, issueCount = 4,
            bookMetadata = book.copy(moods = emptyList()), comicMetadata = comic.copy(locations = emptyList()),
        )
        assertProjections(full.toEntity(1), full.copy(issueCount = 4).toGridRootEntity(), full, grid)
    }

    @Test
    fun absentColumnsAndPresentButBlankListsAreDifferent() {
        assertProjections(item.toEntity(1), item.toGridRootEntity(), item)
        val extras = item.copy(
            bookMetadata = BookMetadata(moods = listOf("Calm")),
            comicMetadata = ComicMetadata(locations = listOf("Mars")),
        )
        assertProjections(extras.toEntity(1), extras.toGridRootEntity(), extras, item)
        val tags = " One \u001F\u001Fone\u001F Two "
        assertProjections(
            item.toEntity(1).copy(bookTagsJson = tags, comicWritersJson = " "),
            item.toGridRootEntity().copy(bookTagsJson = tags, comicWritersJson = " "),
            item.copy(bookMetadata = BookMetadata(tags = listOf("One", "Two")), comicMetadata = ComicMetadata()),
        )
    }

    @Test
    fun unknownSourceIsRejectedAndFormatAndKindFallBackIndependently() {
        val row = item.toEntity(1)
        val root = item.toGridRootEntity()
        assertProjections(row.copy(sourceType = "FUTURE"), root.copy(sourceType = "FUTURE"), null)
        assertProjections(
            row.copy(format = "FUTURE"), root.copy(format = "FUTURE"),
            item.copy(format = FormatType.EPUB, kind = ReadableItemKind.COMIC),
        )
        assertProjections(row.copy(kind = "FUTURE"), root.copy(kind = "FUTURE"), item.copy(kind = ReadableItemKind.BOOK))
    }

    @Test
    fun storedPrefixesRespectSourceSeriesAndEmptyFileType() {
        val held = item.copy(remoteFileType = "|hold|CB7|series1|7|1.5|2|true")
        assertProjections(
            held.toEntity(1), held.toGridRootEntity(),
            item.copy(
                remoteFileType = "CB7", setAside = LibraryReadingStatus.ON_HOLD,
                remoteSeries = RemoteSeries(7, 1.5, serverOrder = 2, grouped = true),
            ),
        )
        val dropped = item.copy(sourceType = SourceType.GRIMMORY, remoteFileType = "|drop|")
        assertProjections(
            dropped.toEntity(1), dropped.toGridRootEntity(),
            dropped.copy(remoteFileType = null, setAside = LibraryReadingStatus.DROPPED),
        )
        val plain = held.copy(sourceType = SourceType.KAVITA)
        assertProjections(plain.toEntity(1), plain.toGridRootEntity(), plain)
    }

    private fun assertProjections(
        row: ReadableItemEntity,
        root: LibraryGridRootEntity,
        expected: ReadableItem?,
        expectedRoot: ReadableItem? = expected,
    ) {
        val dao = database.remoteCatalogDao()
        dao.insertOrReplaceItems(listOf(row))
        val library = checkNotNull(dao.getLibraryItemById(row.id))
        assertEquals("full", expected, row.toDomainOrNull())
        assertEquals("library", expected, library.toDomainOrNull())
        assertEquals("grid", expectedRoot, root.toDomainOrNull())
    }
}
