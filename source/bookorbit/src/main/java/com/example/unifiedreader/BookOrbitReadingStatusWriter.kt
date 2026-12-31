package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.data.bookorbit.BookOrbitBook
import com.example.unifiedreader.data.bookorbit.BookOrbitStatus
import com.example.unifiedreader.data.bookorbit.setAsideStatus
import javax.inject.Inject

class BookOrbitReadingStatusWriter @Inject constructor(private val queue: BookOrbitQueue) : ReadingStatusWriter {
    override suspend fun write(books: List<ReadableItem>, action: ReadingStatusAction) {
        val session = checkNotNull(queue.session)
        check(!session.readOnlyKey && books.all { session.canUpload(it) })
        val status = when (action) {
            ReadingStatusAction.HOLD -> BookOrbitStatus.ON_HOLD
            ReadingStatusAction.DROP -> BookOrbitStatus.ABANDONED
            ReadingStatusAction.RESUME -> BookOrbitStatus.READING
        }
        queue.run(session, replay = false) { api ->
            for (book in books) api.reading.updateStatus(book.bookId, status)
        }
    }
}

internal suspend fun BookOrbitJournalStore.observeReadingStatus(item: ReadableItem, book: BookOrbitBook) {
    val status = book.readStatus.setAsideStatus()
    if (book.hasReadStatus && status != item.setAside) database.readingStatusDao().setAside(listOf(item.id), status)
}
