package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import javax.inject.Inject
import kotlin.coroutines.coroutineContext

class GrimmoryReadingStatusWriter @Inject constructor(
    private val factory: GrimmoryApiFactory,
    private val credentials: GrimmoryCredentialStore,
) : ReadingStatusWriter {
    override suspend fun write(books: List<ReadableItem>, action: ReadingStatusAction) {
        val session = checkNotNull(credentials.sessionFlow.value)
        val ids = books.map { checkNotNull(it.remoteId).toLong() }
        val status = when (action) {
            ReadingStatusAction.HOLD -> "PAUSED"
            ReadingStatusAction.DROP -> "ABANDONED"
            ReadingStatusAction.RESUME -> "READING"
            ReadingStatusAction.RESET -> "UNREAD"
            ReadingStatusAction.FINISH -> "READ"
        }
        val tap = if (LibraryPerfLog.ENABLED) coroutineContext[LibraryStatusPerf] else null
        suspend fun batch() = runWithStoredSessionAddressFailover(
            sessionStore = credentials, session = session, createApi = factory::create,
        ) { api, active ->
            GrimmoryStoredSessionRequestRunner(credentials).run(api, active) { token ->
                api.updateBookStatus(token, ids, status)
            }
        }
        if (tap == null) batch() else tap.request("batchMs", ids.size) { batch() }
    }
}
