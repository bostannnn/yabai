package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitContract
import com.example.unifiedreader.data.bookorbit.BookOrbitServerInfo
import com.example.unifiedreader.data.bookorbit.BookOrbitUnauthorizedException
import io.ktor.http.HttpStatusCode
import javax.inject.Inject
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.serialization.SerializationException

internal const val READING_PAUSED = "BookOrbit sent an unexpected reply. Your library still updates. " +
    "Reading uploads are paused and resume after BookOrbit or yabai is updated."

internal const val READ_ONLY_KEY =
    "This BookOrbit key can only read. Create a key with Read and write to save your reading."

internal val ReadableItem.bookId get() = checkNotNull(remoteId?.toLongOrNull())
internal val ReadableItem.fileId get() = checkNotNull(remoteFileId?.toLongOrNull())
internal val BookOrbitStoredSession.info get() = BookOrbitServerInfo(serverVersion, instanceId, features)
internal val BookOrbitStoredSession.queueHeld get() = newerThanTested && heldVersion == serverVersion
internal fun requireOrbit(valid: Boolean) {
    if (!valid) throw SerializationException("Incomplete BookOrbit reading data.")
}

/** The server names only the target. Associate a merge with the request, never guess within a batch. */
class BookOrbitQueue @Inject constructor(
    private val store: BookOrbitCredentialStore,
    private val server: BookOrbitServer,
) {
    internal val sessions get() = store.sessionFlow
    internal val session get() = store.sessionFlow.value

    internal suspend fun <T> run(
        expected: BookOrbitStoredSession,
        failureMessage: String = PARTIAL_READING_SYNC,
        replay: Boolean = true,
        block: suspend (BookOrbitApi) -> T,
    ): T {
        checkCurrent(expected)
        if (expected.queueHeld) throw BookOrbitMessage(expected.info.updateMessage())
        return runSuspendCatching {
            if (replay) server.withSession(expected, block)
            else block(server.api(expected.activeBaseUrl ?: expected.baseUrl, expected))
        }.getOrElse { failure ->
            throw when {
                failure is BookOrbitUnauthorizedException ->
                    BookOrbitUnauthorizedException(failure.bookOrbitMessage("", false), failure.errorCode)
                failure is BookOrbitApiException && failure.statusCode == HttpStatusCode.Forbidden.value &&
                    failure.errorCode == "API_KEY_READ_ONLY" -> {
                    currentCoroutineContext()[OrbitSyncRun]?.refused = true
                    store.updateIfCurrent(expected) { it.copy(readOnlyKey = true) }
                    BookOrbitMessage(READ_ONLY_KEY)
                }
                BookOrbitContract.shouldHoldQueue(failure, expected.info) -> {
                    store.updateIfCurrent(expected) { it.copy(heldVersion = expected.serverVersion) }
                    BookOrbitMessage(expected.info.updateMessage())
                }
                failure is BookOrbitApiException ->
                    BookOrbitMessage(if (failure.missingPermission) REFUSED_REQUEST else failureMessage)
                else -> failure
            }
        }
    }

    internal suspend fun update(change: (BookOrbitStoredSession) -> BookOrbitStoredSession) =
        store.updateIfCurrent(checkNotNull(session), change)

    internal fun checkCurrent(expected: BookOrbitStoredSession) {
        check(session?.sameAccountAndServer(expected) == true)
    }

    internal suspend fun <T> forBook(item: ReadableItem, block: suspend () -> T): T {
        val current = checkNotNull(session)
        return try {
            block()
        } catch (error: BookOrbitApiException) {
            val target = error.targetBookId
            if (target != null && target != item.bookId && target > 0) {
                store.updateIfCurrent(current) { saved ->
                    val old = item.id.substringAfterLast(':').toLong()
                    saved.copy(mergedBooks = saved.mergedBooks + (old to target))
                }
            }
            throw error
        }
    }
}

internal fun BookOrbitStoredSession.canUpload(item: ReadableItem): Boolean {
    val target = mergedBooks[item.id.substringAfterLast(':').toLongOrNull()]
    val correctTarget = target == null || item.bookId == target
    return !librarySync.needsChoice && item.id !in goneItems && correctTarget
}
