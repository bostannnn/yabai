package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.toDomainOrNull
import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.runBlocking
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class SetReadingStatusUseCaseTest {
    private val source = SourceType.GRIMMORY
    private val db = Room.inMemoryDatabaseBuilder(
        ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
    ).allowMainThreadQueries().build()
    private val books = (1..5).map { id ->
        ReadableItem("item$id", source, "books", remoteId = "$id", title = "Book $id", format = FormatType.EPUB,
            remoteFileType = "EPUB")
    }
    private val first = books.first()
    private val calls = mutableListOf<Pair<List<ReadableItem>, ReadingStatusAction>>()
    private var failure: Exception? = null
    private val change = SetReadingStatusUseCase(db, mapOf(source to ReadingStatusWriter { items, action ->
        calls += items to action
        failure?.let { throw it }
    }))

    init {
        db.remoteCatalogDao().replaceSourceCatalog(source.name, emptyList(), books.map { it.toEntity(1) })
    }

    private fun saved(book: ReadableItem) = db.remoteCatalogDao().getLibraryItemById(book.id)?.toDomainOrNull()?.setAside

    @After
    fun close() = db.close()

    @Test
    fun rejectedWriteKeepsThePreviousStateAndResumeClearsIt() = runBlocking {
        assertEquals(ReadingStatusResult.APPLIED, change.book(first, ReadingStatusAction.HOLD))
        failure = IOException()
        assertEquals(ReadingStatusResult.SERVER_UNAVAILABLE, change.book(first, ReadingStatusAction.DROP))
        assertEquals(LibraryReadingStatus.ON_HOLD, saved(first))
        failure = null
        assertEquals(ReadingStatusResult.APPLIED, change.book(first, ReadingStatusAction.RESUME))
        assertNull(saved(first))
    }

    @Test
    fun seriesSendsOnlyStartedUnfinishedBooksIncludingThoseOnHold() = runBlocking {
        val progress = mapOf(
            first.id to ItemProgressSummary("", 0.4f),
            books[1].id to ItemProgressSummary("", 0.3f, setAside = LibraryReadingStatus.ON_HOLD),
            books[2].id to ItemProgressSummary("", 1f),
            books[3].id to ItemProgressSummary("", 0.1f, currentPage = 1, pageCount = 10),
        )
        assertEquals(ReadingStatusResult.APPLIED, change.series(books, progress, ReadingStatusAction.DROP))
        assertEquals(books.take(2) to ReadingStatusAction.DROP, calls.single())
        assertTrue(books.take(2).all { saved(it) == LibraryReadingStatus.DROPPED })
        assertTrue(books.drop(2).all { saved(it) == null })
    }

    @Test
    fun unsupportedBooksAndUntouchedSeriesNeverWrite() = runBlocking {
        val kavita = first.copy(sourceType = SourceType.KAVITA)
        assertEquals(ReadingStatusResult.UNSUPPORTED, change.book(kavita, ReadingStatusAction.HOLD))
        assertEquals(ReadingStatusResult.NOTHING_TO_CHANGE, change.series(books, emptyMap(), ReadingStatusAction.RESUME))
        assertTrue(calls.isEmpty())
    }

    @Test(expected = CancellationException::class)
    fun cancellationIsNotAConnectionFailure() = runBlocking {
        failure = CancellationException()
        change.book(first, ReadingStatusAction.DROP)
        org.junit.Assert.fail("Expected cancellation to reach the caller")
    }
}
