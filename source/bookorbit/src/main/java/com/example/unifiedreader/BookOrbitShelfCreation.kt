package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.feature.lists.RemoteShelf
import com.example.unifiedreader.feature.lists.ShelfNotice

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
        val baseline = ListSettingEntity(key, previous)
        val old = previous.split(',').mapNotNull { it.toLongOrNull() }.toSet()
        return OrbitCreation(recover(session, before, name, old), baseline)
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
        val refreshed = runSuspendCatching { queue.run(session) { it.collections.index(session) } }
            .getOrNull() ?: throw ShelfNotice(UNCERTAIN)
        recover(session, refreshed, name, before.ids)
    }
    return OrbitCreation(created, baseline)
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
    val match = index.all.singleOrNull { it.id !in old && it.name == name }
        ?.takeIf { it in index.owned && (it.bookCount ?: 0) == 0 } ?: throw ShelfNotice(UNCERTAIN)
    if (match.bookCount == null) {
        val members = runSuspendCatching {
            queue.run(session) { it.collections.members(session, checkNotNull(match.id)) }
        }.getOrNull()
        if (members == null || members.visible.isNotEmpty() || members.hidden.isNotEmpty()) throw ShelfNotice(UNCERTAIN)
    }
    return match.shelf()
}
