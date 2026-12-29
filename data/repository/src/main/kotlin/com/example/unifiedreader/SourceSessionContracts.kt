package com.example.unifiedreader

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.StateFlow

interface StoredSourceSession {
    val sourceType: SourceType
    val displayName: String
    val baseUrl: String
    val backupBaseUrl: String?
    val activeBaseUrl: String?
    val username: String

    fun sameAccount(other: StoredSourceSession): Boolean = username == other.username
}

/** A saved sign-in that can switch which of its addresses (main or backup) is in use. */
interface AddressedSession<Self : AddressedSession<Self>> : StoredSourceSession {
    /** This sign-in with [activeBaseUrl] as the address in use. */
    fun withActiveBaseUrl(activeBaseUrl: String): Self
}

interface SourceSessionStore<T : StoredSourceSession> {
    val sessionFlow: StateFlow<T?>

    /** Persistent stores advance this under the writer lock on address changes and explicit resets. */
    val addressRevision: Long get() = 0L

    /** Capture before preparing a connection. Check inside updateSession, under the writer lock. */
    fun beginSignIn(): () -> Boolean {
        val previous = sessionFlow.value
        return { sessionFlow.value === previous }
    }

    suspend fun save(
        session: T,
    )

    suspend fun clear()

    /** Return null to skip the write. Persistent stores serialize this with save and clear. */
    suspend fun updateSession(resetAddress: Boolean = false, transform: (T?) -> T?) {
        val current = sessionFlow.value
        val next = transform(current) ?: return
        if (next != current) save(next)
    }
}

// A form may match just one address to edit the other. A late write must match both as originally configured.
fun StoredSourceSession.sameAccountAndServer(other: StoredSourceSession): Boolean =
    sourceType == other.sourceType && sameAccount(other) &&
        baseUrl == other.baseUrl && backupBaseUrl == other.backupBaseUrl

suspend fun <T : StoredSourceSession> SourceSessionStore<T>.updateIfCurrent(
    expected: T,
    transform: (T) -> T,
) {
    updateSession { current -> current?.takeIf { it.sameAccountAndServer(expected) }?.let(transform) }
}

fun <T : StoredSourceSession> SourceSessionStore<T>.activeSessionFor(
    item: ReadableItem,
): T? = sessionFlow.value?.takeIf { session ->
    session.sourceType == item.sourceType
}

fun StoredSourceSession.matchesServerIdentity(
    baseUrl: String,
    backupBaseUrl: String?,
    username: String,
): Boolean {
    if (this.username != username) return false
    val requestedCandidates = buildList {
        add(baseUrl)
        backupBaseUrl?.takeIf(String::isNotBlank)?.let(::add)
    }.distinct()
    return configuredBaseUrlCandidates().any(requestedCandidates::contains)
}

fun StoredSourceSession.configuredBaseUrlCandidates(): List<String> = buildList {
    add(baseUrl)
    backupBaseUrl?.takeIf(String::isNotBlank)?.let(::add)
}.distinct()

fun StoredSourceSession.baseUrlCandidates(): List<String> = buildList {
    activeBaseUrl?.takeIf(String::isNotBlank)?.let(::add)
    add(baseUrl)
    backupBaseUrl?.takeIf(String::isNotBlank)?.let(::add)
}.distinct()

fun List<ReadableItem>.forSource(
    sourceType: SourceType,
): List<ReadableItem> = filter { item ->
    item.sourceType == sourceType
}
