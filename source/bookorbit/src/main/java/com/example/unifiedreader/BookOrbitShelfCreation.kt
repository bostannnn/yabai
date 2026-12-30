package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.feature.lists.RemoteShelf
import com.example.unifiedreader.feature.lists.ShelfNotice

private const val AMBIGUOUS = "Couldn't identify the new shelf. Check your shelves in BookOrbit."
private const val UNCERTAIN = "Couldn't create the shelf. Refresh Lists to see if it was created."

internal data class OrbitCreation(val shelf: RemoteShelf, val baseline: ListSettingEntity)

// The preflight also makes an explicit retry after a crash safe. No HTTP failover for POST.
internal suspend fun BookOrbitListEdits.createOnce(session: BookOrbitStoredSession, name: String): OrbitCreation {
    val key = "orbit-create:${session.listOwner}:${name.sha256Hex()}"
    val previous = settings.settingValue(key)
    val before = runSuspendCatching { queue.run(session) { it.collections.index(session) } }.getOrElse {
        throw if (previous != null) ShelfNotice(UNCERTAIN) else it
    }
    if (previous != null) {
        before.adopt(name, ListSettingEntity(key, previous))?.let { return it }
        // Replace the stale baseline atomically before the user's new POST.
    }
    val baseline = ListSettingEntity(key, before.ids.joinToString(","))
    write(session) { settings.upsertSetting(baseline) }
    val created = runSuspendCatching {
        queue.run(session, replay = false) { api ->
            val result = checkNotNull(api.collections.create(name))
            requireOrbit(result.id !in before.ids && result.ownedBy(session))
            result.shelf(name)
        }
    }.getOrElse { failure ->
        checkRefusal(session, baseline, failure)
        recheck(session, name, before.ids)
    }
    return OrbitCreation(created, baseline)
}

private suspend fun BookOrbitListEdits.recheck(
    session: BookOrbitStoredSession, name: String, old: Set<Long>,
): RemoteShelf {
    val refreshed = runSuspendCatching { queue.run(session) { it.collections.index(session) } }
        .getOrNull() ?: throw ShelfNotice(UNCERTAIN)
    if (refreshed.owned.none { it.id !in old && it.name == name }) {
        throw ShelfNotice("Couldn't create the shelf. Try again.")
    }
    return recover(session, refreshed, name, old)
}

private fun OrbitIndex.adopt(name: String, baseline: ListSettingEntity): OrbitCreation? {
    val old = baseline.value.split(',').mapNotNull { it.toLongOrNull() }.toSet()
    val candidates = owned.filter { it.id !in old && it.name == name }
    if (candidates.isEmpty()) return null
    val match = candidates.singleOrNull() ?: throw ShelfNotice(AMBIGUOUS)
    return OrbitCreation(match.shelf(), baseline)
}

private suspend fun BookOrbitListEdits.checkRefusal(
    session: BookOrbitStoredSession, baseline: ListSettingEntity, failure: Throwable,
) {
    if (failure is BookOrbitMessage && failure.text == READ_ONLY_KEY) {
        write(session) { settings.deleteSettingIfCurrent(baseline.key, baseline.value) }
        throw ShelfNotice(READ_ONLY_KEY)
    }
}

private suspend fun BookOrbitListEdits.recover(
    session: BookOrbitStoredSession, index: OrbitIndex, name: String, old: Set<Long>,
): RemoteShelf {
    val match = index.owned.singleOrNull { it.id !in old && it.name == name }
        ?.takeIf { (it.bookCount ?: 0) == 0 } ?: throw ShelfNotice(AMBIGUOUS)
    if (match.bookCount == null) {
        val members = runSuspendCatching {
            queue.run(session) { it.collections.members(session, checkNotNull(match.id)) }
        }.getOrNull()
        if (members == null || members.visible.isNotEmpty() || members.hidden.isNotEmpty()) throw ShelfNotice(AMBIGUOUS)
    }
    return match.shelf()
}
