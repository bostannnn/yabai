package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Test

class ListsSourceOrderTest {
    @Test
    fun `catalog sections chips and overview rows follow the rail`() {
        val lists = listOf(SourceType.KAVITA, SourceType.GRIMMORY).map { source ->
            UserList(
                id = source.name, name = source.name, description = null, kind = UserListKind.ServerShelf,
                order = UserListOrder.Title, hideFinished = false, createdAtEpochMillis = 0,
                updatedAtEpochMillis = 0, lastOpenedAtEpochMillis = 0, entries = emptyList(),
                server = ServerListRef(sourceType = source, remoteId = source.name, isOwned = true),
            )
        }
        val catalog = ListsCatalog(
            own = emptyList(), server = lists, preferences = emptyMap(), showing = ListsShowing(),
            progressByItemId = emptyMap(), sourceOrder = listOf(SourceType.GRIMMORY, SourceType.LOCAL, SourceType.KAVITA),
        )
        val expected = listOf(SourceType.GRIMMORY, SourceType.KAVITA)
        assertEquals(expected, catalog.servers)
        assertEquals(expected.map { ListsFilter.Server(it) }, catalog.places.drop(2).map { it.first })
        assertEquals(expected, catalog.overview().servers.map { it.filter.sourceType })
        assertEquals(lists, catalog.server)
    }
}
