package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.ListSettingEntity
import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.observeShelves
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flatMapLatest
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.flow.map

private const val OWNER = "orbit-cache-owner"

internal fun BookOrbitListEdits.ownsCache(session: BookOrbitStoredSession) =
    settings.settingValue(OWNER) == session.listOwner

// Subscribe to fresh rows only after BOTH the restored credentials and Room agree.
// Combining a new owner with a replayed list snapshot would expose the old owner's books.
internal fun BookOrbitListEdits.cacheOwners() = combine(
    queue.sessions.map { it?.listOwner }.distinctUntilChanged(),
    settings.observeSettings().map { rows -> rows.firstOrNull { it.key == OWNER }?.value }.distinctUntilChanged(),
) { owner, cached -> owner?.takeIf { it == cached } }.distinctUntilChanged()

@OptIn(ExperimentalCoroutinesApi::class)
internal fun BookOrbitListEdits.wantedForOwner(rows: Flow<List<UserListEntryEntity>>) =
    cacheOwners().flatMapLatest { owner ->
        rows.map { entries ->
            if (owner != null && owner == queue.session?.listOwner) entries
            else entries.filterNot { it.listId == WANT_LIST && it.sourceType == orbitSource.name }
        }
    }

@OptIn(ExperimentalCoroutinesApi::class)
internal fun BookOrbitListEdits.shelvesForOwner() = cacheOwners().flatMapLatest { owner ->
    if (owner == null) flowOf(emptyList())
    else database.serverListDao().observeShelves(orbitSource, UserListKind.ServerShelf).map { shelves ->
        if (queue.session?.listOwner == owner) shelves else emptyList()
    }
}

// Called inside the same transaction as the first write. Unmarked Want to read entries
// predate server lists and are migrated separately. Owner-specific queues survive a switch.
internal fun BookOrbitListEdits.claimCache(session: BookOrbitStoredSession, switched: Boolean = false) {
    val old = settings.settingValue(OWNER)
    if (old == session.listOwner && !switched) return
    database.serverListDao().replaceKind(orbitSource.name, UserListKind.ServerShelf.name, emptyList(), emptyList())
    if (old != null || switched) {
        val local = database.userListDao()
        val id = UserListIds.WantToRead
        local.getEntries(id).filter { it.sourceType == orbitSource.name }.map { it.itemId }
            .chunked(LIST_BATCH_SIZE).forEach { local.deleteEntries(id, it) }
    }
    settings.upsertSetting(ListSettingEntity(OWNER, session.listOwner))
}

// Migrate before the first merge, observation or flush, while queued edits still identify fresh taps.
internal fun BookOrbitListEdits.migrateWanted(session: BookOrbitStoredSession) {
    claimCache(session)
    val marker = "orbit-wanted-migrated:${session.listOwner}"
    if (settings.settingValue(marker) != null) return
    val list = UserListIds.WantToRead
    val queued = pending(session, list).mapTo(hashSetOf()) { it.itemId }
    for (row in database.userListDao().getEntries(list)) {
        if (row.sourceType == orbitSource.name && row.itemId !in queued) {
            put(session, list, OrbitListChange(row.itemId, row.libraryId, true, row.addedAtEpochMillis))
        }
    }
    settings.upsertSetting(ListSettingEntity(marker, "1"))
}
