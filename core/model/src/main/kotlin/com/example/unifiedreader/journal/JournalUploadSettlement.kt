package com.example.unifiedreader.journal

import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.withContext

/** The server already accepted the upload. Retry only the local write while the caller still owns the lock. */
suspend fun settleAcceptedJournalUpload(settle: suspend () -> Unit) {
    withContext(NonCancellable) {
        runSuspendCatching { settle() }.getOrElse { failure ->
            if (failure !is Exception) throw failure
            settle()
        }
    }
    currentCoroutineContext().ensureActive()
}
