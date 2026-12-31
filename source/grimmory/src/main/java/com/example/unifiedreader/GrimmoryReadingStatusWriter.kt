package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import javax.inject.Inject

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
        runWithStoredSessionAddressFailover(
            sessionStore = credentials, session = session, createApi = factory::create,
        ) { api, active ->
            GrimmoryStoredSessionRequestRunner(credentials).run(api, active) { token ->
                api.updateBookStatus(token, ids, status)
            }
        }
    }
}
