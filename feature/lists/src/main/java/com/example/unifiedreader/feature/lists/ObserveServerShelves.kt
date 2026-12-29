package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.database.dao.ServerListDao
import com.example.unifiedreader.core.database.entity.ServerListItemEntity
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.combine
import kotlinx.coroutines.flow.flowOn

fun ServerListDao.observeShelves(
    sourceType: SourceType,
    kind: UserListKind,
    ioDispatcher: CoroutineDispatcher = Dispatchers.IO,
): Flow<List<ServerShelf>> =
    combine(observeLists(), observeItems()) { lists, items ->
        val itemsByList = items.groupBy(ServerListItemEntity::listId)
        lists
            .filter { it.sourceType == sourceType.name && it.kind == kind.name }
            .mapNotNull { list -> list.toModelOrNull(itemsByList[list.id].orEmpty()) }
            .sortedWith(compareBy(String.CASE_INSENSITIVE_ORDER) { it.remote.name })
    }.flowOn(ioDispatcher)
