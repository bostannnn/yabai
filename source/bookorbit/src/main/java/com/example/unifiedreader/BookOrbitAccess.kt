package com.example.unifiedreader

import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitLibrary
import io.ktor.http.HttpStatusCode
import kotlin.coroutines.AbstractCoroutineContextElement
import kotlin.coroutines.CoroutineContext
import kotlinx.coroutines.currentCoroutineContext

internal const val REFUSED_REQUEST = "BookOrbit refused this request. Check the key and its access to this library."

// Read keys are capped at viewer. A viewer or a missing level proves nothing about writes.
internal fun List<BookOrbitLibrary>.confirmsWriteAccess() = any { it.accessLevel == "editor" || it.accessLevel == "owner" }

internal suspend fun BookOrbitCredentialStore.rememberAccess(
    expected: BookOrbitStoredSession, verified: BookOrbitStoredSession, writable: Boolean = false,
) {
    if (!expected.sameAccountAndServer(verified) || !expected.sameOwner(verified)) throw BookOrbitMessage(INCOMPLETE_SYNC)
    updateIfCurrent(expected) { current ->
        check(current.sameOwner(verified))
        current.copy(
            canDownload = verified.canDownload, readOnlyKey = current.readOnlyKey && !writable,
            serverVersion = verified.serverVersion, features = verified.features,
            verifiedAddressHash = verified.verifiedAddressHash,
            heldVersion = current.heldVersion?.takeIf { it == verified.serverVersion },
            userId = verified.userId, instanceId = verified.instanceId ?: current.instanceId,
        )
    }
}

// One opportunity per sync, shared across reading, Want to read and shelves.
// Background flushes still respect the saved denial. A read or a failed write cannot clear it.
internal class OrbitSyncRun : AbstractCoroutineContextElement(Key) {
    companion object Key : CoroutineContext.Key<OrbitSyncRun>
    var refused = false
    val times = OrbitServerTimes()
    val skipped = mutableSetOf<String>()
    var historyIds: Set<Long> = emptySet()
}

internal suspend fun BookOrbitQueue.mayWrite(): Boolean {
    val current = session ?: return false
    return !current.queueHeld && (!current.readOnlyKey || currentCoroutineContext()[OrbitSyncRun]?.refused == false)
}

// The policy guard refused this write before the controller ran. Undo only its uncertainty,
// never an edit made while the response was in flight.
internal suspend fun <T> BookOrbitListEdits.restoreIfReadOnly(
    session: BookOrbitStoredSession, sent: List<OrbitListEdit>, send: suspend () -> T,
): T = try {
    send()
} catch (failure: BookOrbitApiException) {
    if (failure.statusCode == HttpStatusCode.Forbidden.value && failure.errorCode == "API_KEY_READ_ONLY") {
        write(session) {
            for (edit in sent) {
                if (!edit.uncertain || !isCurrent(edit)) continue
                val sign = if (edit.added) "+" else "-"
                settings.upsertSetting(edit.row.copy(value = sign + edit.row.value.drop(1)))
                if (edit.row.key.substringBeforeLast(':').endsWith(":$WANT_LIST")) {
                    settings.resolveTransition(session, edit.book, null)
                }
            }
        }
    }
    throw failure
}
