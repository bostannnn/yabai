package com.example.unifiedreader

import android.content.SharedPreferences
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.data.bookorbit.BookOrbitCatalogEntry
import java.io.IOException

internal interface OrbitIndexOwner {
    val index: OrbitIndexStore
}

internal val BookOrbitStoredSession.indexOwner: String
    get() = "$listOwner|${librarySync.confirmed}|${librarySync.ids.sorted().joinToString(",")}".sha256Hex()

private const val HASH_LENGTH = 16

internal fun BookOrbitCatalogEntry.fingerprint(): String = listOf(
    revision(), updatedAt, hasReadStatus, readStatus?.status, readStatus?.source, readStatus?.startedAt,
    readStatus?.finishedAt, readStatus?.updatedAt, lastReadAt, rawProgress, personalRating, item.remoteFileType, primarySize,
).joinToString("|").sha256Hex().take(HASH_LENGTH)

internal data class OrbitCardIndex(
    val owner: String,
    val revisions: Map<Long, String>,
    val fingerprints: Map<Long, String>,
    val order: List<Long> = emptyList(),
    val deferred: Set<Long> = emptySet(),
    val handledHistory: Set<Long> = emptySet(),
) {
    fun encode(): String {
        val cards = revisions.entries.joinToString(",") { (id, revision) -> "$id:$revision:${fingerprints[id].orEmpty()}" }
        return listOf(owner, order.joinToString(","), deferred.joinToString(","), handledHistory.joinToString(","), cards)
            .joinToString("|")
    }
}

private fun String.ids() = split(',').mapNotNull(String::toLongOrNull)

private fun String.decodeIndex(): OrbitCardIndex {
    val fields = split('|').iterator()
    val owner = fields.next()
    val order = fields.next().ids()
    val deferred = fields.next().ids().toSet()
    val history = fields.next().ids().toSet()
    val entries = fields.next()
    val revisions = mutableMapOf<Long, String>()
    val hashes = mutableMapOf<Long, String>()
    for (entry in entries.split(',')) {
        if (entry.isEmpty()) continue
        val id = entry.substringBefore(':').toLong()
        revisions[id] = entry.substringAfter(':').substringBeforeLast(':')
        val hash = entry.substringAfterLast(':')
        if (hash.isNotEmpty()) hashes[id] = hash
    }
    return OrbitCardIndex(owner, revisions, hashes, order, deferred, history)
}

// A different preferences FILE matters: committing one field rewrites the entire XML file.
// Publication is serialized by the credential writer. A missing index requires a new baseline.
internal class OrbitIndexStore(
    private val preferences: SharedPreferences? = null,
    private val cipher: GrimmoryCredentialCipher? = null,
) {
    private val field = "cards"
    @Volatile private var current = preferences?.getString(field, null)?.let {
        runCatching { checkNotNull(cipher).decrypt(it).decodeIndex() }.getOrNull()
    }

    fun read(session: BookOrbitStoredSession) = current?.takeIf { it.owner == session.indexOwner }

    fun save(next: OrbitCardIndex?) {
        if (next == current) return
        if (preferences != null) {
            val encoded = next?.let { checkNotNull(cipher).encrypt(it.encode()) }
            if (!preferences.edit().putString(field, encoded).commit()) throw IOException("Couldn’t save the library refresh.")
        }
        current = next
    }

    // Only a session without an index may still use the old slice-1 field. Never copy
    // an outgoing owner's revisions into an incoming owner's legacy field.
    fun legacyRevisions(session: BookOrbitStoredSession): Map<Long, String>? {
        val previous = current ?: return session.cardRevisions
        if (previous.owner != session.indexOwner) save(null)
        return null
    }
}
