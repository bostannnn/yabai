package com.example.unifiedreader

import com.example.unifiedreader.core.model.ListRules
import com.example.unifiedreader.feature.lists.ServerShelfStore
import com.example.unifiedreader.feature.lists.UserListOrder

internal interface OrbitShelfOperations : ServerShelfStore {
    override suspend fun rename(listId: String, name: String) = Unit
    override suspend fun reorder(listId: String, orderedItemIds: List<String>) = Unit
    override suspend fun setOrder(listId: String, order: UserListOrder) = Unit
    override suspend fun createRuled(name: String, rules: ListRules): String = throw UnsupportedOperationException()
    override suspend fun updateRuled(listId: String, name: String, rules: ListRules): Unit = throw UnsupportedOperationException()
}
