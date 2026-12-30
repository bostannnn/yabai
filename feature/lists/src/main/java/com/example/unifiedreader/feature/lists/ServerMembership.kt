package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.database.dao.ServerListDao
import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.model.SourceType

// Old Grimmory and Kavita rows use zero for omitted metadata. Keep it ambiguous until a
// membership read or edit confirms an empty list. BookOrbit already stores the checked total.
private const val ConfirmedEmpty = -1

internal val ServerListEntity.isConfirmedEmpty: Boolean
    get() = remoteItemCount == ConfirmedEmpty || (sourceType == SourceType.BOOKORBIT.name && remoteItemCount == 0)

/** An empty response supersedes metadata. A shorter nonempty answer may omit members. */
internal fun ServerListEntity.withMembershipSize(size: Int): ServerListEntity =
    withConfirmedTotal(if (size == 0) 0 else maxOf(remoteItemCount, size))

internal fun ServerListEntity.withConfirmedTotal(total: Int): ServerListEntity =
    copy(remoteItemCount = if (total == 0) ConfirmedEmpty else total)

internal fun ServerListDao.applyMembershipChange(list: ServerListEntity, accepted: List<String>, onShelf: Boolean) {
    val before = getItems(list.id)
    val changed = accepted.toHashSet()
    val present = before.count { it.itemId in changed }
    val delta = if (onShelf) changed.size - present else -present
    if (onShelf) addItems(list.id, accepted) else deleteItems(list.id, accepted)
    if (delta != 0) upsertList(list.withConfirmedTotal(maxOf(list.remoteItemCount, before.size) + delta))
}
