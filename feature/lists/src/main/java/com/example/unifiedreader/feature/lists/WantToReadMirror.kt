package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job

/**
 * A server's own Want to read, kept in step with the app's for that server's books. Kavita keeps
 * whole series there, so a book stands for its series. The app implements it per server; a call
 * throws when the server refuses or can't be reached, and does nothing while it isn't connected.
 */
interface ServerWantToRead {
    val sourceType: SourceType

    /** The series [item] belongs to on the server, or null when it isn't the server's or has none. */
    fun seriesIdOf(item: ReadableItem): String?

    suspend fun add(seriesIds: Set<String>)

    suspend fun remove(seriesIds: Set<String>)
}

/** A refused series change leaves the device edit intact. BookOrbit queues its own delta in the store. */
internal class WantToReadMirror(
    private val server: ServerWantToRead,
    private val scope: CoroutineScope,
    private val itemById: (String) -> ReadableItem?,
) {
    fun change(
        list: UserList,
        changed: List<ReadableItem>,
        added: Boolean,
        onFailure: (String) -> Unit,
        additions: List<ReadableItem> = emptyList(),
    ): Job? {
        val remaining = list.entries.mapNotNullTo(additions.toMutableList()) { itemById(it.itemId) }
        val seriesIds = wantToReadSeriesChange(changed, added, remaining, server::seriesIdOf)
        if (seriesIds.isEmpty()) return null
        return scope.launchListChange(onError = { error ->
            val source = server.sourceType.displayName()
            onFailure("$source's Want to read didn't change: ${error.message ?: "$source couldn't be reached"}")
        }) {
            if (added) server.add(seriesIds) else server.remove(seriesIds)
        }
    }
}

/**
 * The series a change to Want to read puts on the server's Want to read ([added]) or takes off it.
 * [remaining] holds the original picks plus any simultaneous additions when removing books.
 * A series on both sides of the edit stays on the server without a request in either direction.
 */
fun wantToReadSeriesChange(
    changed: Collection<ReadableItem>,
    added: Boolean,
    remaining: Collection<ReadableItem>,
    seriesIdOf: (ReadableItem) -> String?,
): Set<String> {
    val series = changed.mapNotNullTo(LinkedHashSet(), seriesIdOf)
    val removedIds: Set<String> = if (added) emptySet() else changed.mapTo(HashSet(), ReadableItem::id)
    val stillWanted = remaining.asSequence().filterNot { it.id in removedIds }.mapNotNullTo(HashSet(), seriesIdOf)
    return series - stillWanted
}
