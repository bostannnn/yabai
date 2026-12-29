package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.database.entity.ServerListEntity
import com.example.unifiedreader.core.database.entity.ServerListItemEntity
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ServerShelfSourceGuardTest {
    @Test
    fun `unknown shelf is omitted while all known sources retain shelf fields order and counts`() {
        SourceType.entries.forEach { source ->
            val row = shelf(source.name)
            val items = listOf(ServerListItemEntity(row.id, "second", 1), ServerListItemEntity(row.id, "first", 0))
            val expected = ServerShelf(
                id = row.id, sourceType = source,
                remote = RemoteShelf(
                    remoteId = "remote", name = "Shelf", icon = "book", iconType = "symbol", isPublic = true,
                    isOwned = false, sortField = "title", itemCount = 2, rules = "rules", startYear = 2000, endYear = 2020,
                ),
                order = UserListOrder.DateAdded, hideFinished = true, itemIds = listOf("first", "second"),
            )
            assertEquals(expected, row.toModelOrNull(items))
            assertNull(row.copy(sourceType = "FUTURE_SERVER").toModelOrNull(items))
            val visible = listOf(row, row.copy(id = "hidden", sourceType = "FUTURE_SERVER"))
                .mapNotNull { it.toModelOrNull(items) }
            assertEquals(listOf(expected), visible)
            assertEquals(2, visible.sumOf { it.remote.itemCount })
            val readingList = row.copy(kind = UserListKind.ServerReadingList.name)
            assertEquals(
                expected.copy(order = UserListOrder.Custom, isOrdered = true, kind = UserListKind.ServerReadingList),
                readingList.toModelOrNull(items),
            )
        }
    }

    @Test
    fun `store omits unknown shelves and retains their stored rows while disconnected`() = runTest {
        val dao = FakeServerListDao()
        val known = shelf(SourceType.GRIMMORY.name)
        val hidden = known.copy(id = "hidden", sourceType = "FUTURE_SERVER")
        dao.upsertLists(listOf(known, hidden))
        val store = RoomServerShelfStore(
            dao, OfflineShelfClient(), ioDispatcher = StandardTestDispatcher(testScheduler),
        )
        store.refresh()
        val visible = store.shelves.first()
        assertEquals(listOf(checkNotNull(known.toModelOrNull(emptyList()))), visible)
        assertEquals(2, visible.sumOf { it.remote.itemCount })
        assertEquals(hidden, dao.getList(hidden.id))
    }

    @Test
    fun `known shelf still uses existing defaults for unknown kind and order`() {
        val row = shelf(SourceType.GRIMMORY.name).copy(kind = "FUTURE", orderMode = "FUTURE")
        val result = checkNotNull(row.toModelOrNull(emptyList()))
        assertEquals(UserListKind.ServerShelf, result.kind)
        assertEquals(UserListOrder.Title, result.order)
        assertEquals(false, result.isOrdered)
    }
}

private fun shelf(source: String) = ServerListEntity(
    id = "shelf", sourceType = source, kind = UserListKind.ServerShelf.name, remoteId = "remote", name = "Shelf",
    icon = "book", iconType = "symbol", isPublic = true, isOwned = false, remoteSortField = "title", remoteItemCount = 2,
    orderMode = UserListOrder.DateAdded.name, hideFinished = true, syncedAtEpochMillis = 123L,
    rules = "rules", startYear = 2000, endYear = 2020,
)

private class OfflineShelfClient : ServerShelfClient {
    override val sourceType = SourceType.GRIMMORY
    override suspend fun fetchShelves(): List<RemoteShelfContents>? = null
    override suspend fun createShelf(name: String): RemoteShelf = error("Offline")
    override suspend fun renameShelf(shelf: RemoteShelf, name: String): RemoteShelf = error("Offline")
    override suspend fun deleteShelf(remoteId: String): Unit = error("Offline")
    override suspend fun setOnShelf(remoteId: String, itemIds: List<String>, onShelf: Boolean): Unit = error("Offline")
    override suspend fun fetchItems(remoteId: String): List<String> = error("Offline")
}
