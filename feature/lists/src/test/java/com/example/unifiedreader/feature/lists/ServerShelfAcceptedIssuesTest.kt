package com.example.unifiedreader.feature.lists

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.runSuspendCatching
import kotlinx.coroutines.cancel
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ServerShelfAcceptedIssuesTest {
    private val dao = FakeServerListDao()
    private val accepted = mutableListOf<String>()
    private val issues = listOf("1", "2").map { id ->
        ReadableItem(
            id = "kavita:item:$id", sourceType = SourceType.KAVITA, libraryId = "l", title = id, format = FormatType.CBZ,
        )
    }

    private fun readingList(onIssue: suspend (String) -> Unit) = object : ServerShelfClient by FakeShelfClient(isOrdered = true) {
        override val sourceType = SourceType.KAVITA

        override suspend fun setOnShelf(remoteId: String, itemIds: List<String>, onShelf: Boolean) {
            itemIds.forEach { id ->
                currentCoroutineContext().ensureActive()
                onIssue(id)
            }
        }
    }

    @Test
    fun `a refused second issue leaves the accepted first issue in Room`() = runTest {
        val client = readingList { id ->
            if (id == issues.last().id) error("Refused")
            accepted += id
        }
        val store = RoomServerShelfStore(dao, client, StandardTestDispatcher(testScheduler))
        val list = store.createShelf("Issues")

        val result = runSuspendCatching { store.setInShelf(list, issues, inShelf = true) }

        assertEquals("Refused", result.exceptionOrNull()?.message)
        assertEquals(listOf(issues.first().id), accepted)
        assertEquals(accepted, dao.getItems(list).map { it.itemId })
    }

    @Test
    fun `cancellation after acceptance records the issue and stops further requests`() = runTest {
        val client = readingList { id ->
            accepted += id
            currentCoroutineContext().cancel()
        }
        val store = RoomServerShelfStore(dao, client, StandardTestDispatcher(testScheduler))
        val list = store.createShelf("Issues")
        var returned = false
        val edit = launch {
            store.setInShelf(list, issues, inShelf = true)
            returned = true
        }
        edit.join()

        assertTrue(edit.isCancelled)
        assertEquals(false, returned)
        assertEquals(listOf(issues.first().id), accepted)
        assertEquals(accepted, dao.getItems(list).map { it.itemId })
    }
}
