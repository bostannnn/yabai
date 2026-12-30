package com.example.unifiedreader

import io.ktor.http.HttpStatusCode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitContract
import java.util.concurrent.ConcurrentHashMap
import kotlinx.serialization.SerializationException

internal const val PARTIAL_READING_SYNC = "BookOrbit could not sync your reading. Try syncing the library again."

internal fun Throwable.itemFailure(session: BookOrbitStoredSession): Boolean {
    if (BookOrbitContract.shouldHoldQueue(this, session.info)) return false
    return this is SerializationException || this is BookOrbitApiException &&
        statusCode != HttpStatusCode.Unauthorized.value &&
        !(statusCode == HttpStatusCode.Forbidden.value && errorCode == "API_KEY_READ_ONLY")
}

internal class OrbitFailures(private val queue: BookOrbitQueue) {
    private val failed = ConcurrentHashMap.newKeySet<String>()
    @Volatile
    private var refused = false
    fun failed(item: ReadableItem) = item.id in failed
    fun defer(item: ReadableItem) {
        failed.add(item.id)
    }

    fun problem() = if (failed.isEmpty()) null else
        BookOrbitMessage(if (refused) REFUSED_REQUEST else PARTIAL_READING_SYNC)

    suspend fun <T> attempt(item: ReadableItem, work: suspend () -> T): T? =
        runSuspendCatching { queue.forBook(item, work) }.getOrElse { failure ->
            if (!failure.itemFailure(checkNotNull(queue.session))) throw failure
            if (failure is BookOrbitApiException && failure.missingPermission) refused = true
            failed.add(item.id)
            null
        }
}
