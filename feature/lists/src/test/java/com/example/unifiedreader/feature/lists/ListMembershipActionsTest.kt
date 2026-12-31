package com.example.unifiedreader.feature.lists

import java.io.IOException
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class ListMembershipActionsTest {
    @Test
    fun `a refused shelf removal reports the reason and keeps the cached book`() = runTest {
        val client = FakeShelfClient().apply {
            shelves = listOf(RemoteShelfContents(RemoteShelf("4", "Club"), listOf("book")))
            failMembership = true
        }
        val store = RoomServerShelfStore(FakeServerListDao(), client, StandardTestDispatcher(testScheduler))
        store.refresh()
        val before = store.shelves.first().single()
        val failures = mutableListOf<String>()

        launchShelfChange(store, { failures += it }) {
            store.removeFromShelf(before.id, before.itemIds)
        }.join()

        assertEquals(listOf("Grimmory didn't save that: Refused."), failures)
        assertEquals(before, store.shelves.first().single())
    }

    @Test
    fun `shelf notices pass through and cancellation never reports a failure`() = runTest {
        val store = RoomServerShelfStore(FakeServerListDao(), FakeShelfClient(), StandardTestDispatcher(testScheduler))
        val failures = mutableListOf<String>()
        val report = { message: String -> failures += message }

        launchShelfChange(store, report) { throw ShelfNotice("Still pending") }.join()
        launchShelfChange(store, report) { throw IOException("offline") }.join()
        val cancelled = launchShelfChange(store, report) { throw CancellationException("closed") }
        cancelled.join()

        assertTrue(cancelled.isCancelled)
        assertEquals(listOf("Still pending", "Couldn't reach Grimmory, so nothing changed."), failures)
    }
}
