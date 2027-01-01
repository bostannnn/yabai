package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitReadStatus
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.setAsideStatus
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import javax.inject.Inject
import kotlin.coroutines.coroutineContext

class BookOrbitReadingStatusWriter @Inject constructor(
    private val queue: BookOrbitQueue,
    private val wanted: BookOrbitWantToRead,
) : ReadingStatusWriter {
    override suspend fun write(books: List<ReadableItem>, action: ReadingStatusAction) {
        val session = checkNotNull(queue.session)
        val book = books.single()
        check(!session.readOnlyKey && session.canUpload(book))
        val status = when (action) {
            ReadingStatusAction.HOLD -> BookOrbitStatus.ON_HOLD
            ReadingStatusAction.DROP -> BookOrbitStatus.ABANDONED
            ReadingStatusAction.RESUME -> BookOrbitStatus.READING
            ReadingStatusAction.RESET -> BookOrbitStatus.UNREAD
            ReadingStatusAction.FINISH -> BookOrbitStatus.READ
        }
        val before = wanted.generation
        val tap = if (LibraryPerfLog.ENABLED) coroutineContext[LibraryStatusPerf] else null
        suspend fun patch() = queue.run(session, replay = false) { api ->
            api.reading.updateStatus(book.bookId, status)
        }
        val receipt = if (tap == null) patch() else tap.request("patchMs", 1) { patch() }
        wanted.observe(session, book, receipt ?: BookOrbitReadStatus(status.value), before)
    }
}

internal suspend fun BookOrbitJournalStore.observeReadingStatus(
    item: ReadableItem, book: BookOrbitBook, before: LibraryReadingStatus?,
) {
    val status = book.readStatus.setAsideStatus()
    if (book.hasReadStatus && status != before) database.readingStatusDao().setAside(listOf(item.id), status)
}
