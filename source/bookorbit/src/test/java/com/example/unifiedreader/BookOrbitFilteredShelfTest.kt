package com.example.unifiedreader

import io.ktor.http.HttpStatusCode
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitFilteredShelfTest {
    private val shelf = "bookorbit:shelf:1"
    private val item = orbitItem(1)

    @Test
    fun absentAtPreflightNeedsVisibleDetail() = exercise(conflict = false)

    @Test
    fun absentAfterConflictAndRefreshNeedsVisibleDetail() = exercise(conflict = true)

    private fun exercise(conflict: Boolean) = runTest {
        var member = true
        var visible = false
        OrbitReadingDevice { call ->
            when (call.route) {
                "GET collections" -> """[{"id":1,"isOwner":true,"name":"Sample shelf"}]"""
                "GET collections/1/books" -> if (member) page(0, 1, card(1)) else page(0, 0, "")
                "GET books/1" -> if (visible) card(1) else throw OrbitHttpFailure(HttpStatusCode.NotFound)
                "DELETE collections/1/books" -> {
                    member = false
                    throw OrbitHttpFailure(HttpStatusCode.Conflict)
                }
                else -> error(call.route)
            }
        }.use { device ->
            val lists = OrbitLists(device, item)
            lists.refresh()
            member = conflict
            lists.store.removeFromShelf(shelf, listOf(item.id))
            assertEquals(conflict, lists.edits.pending(device.session, shelf).single().uncertain)
            lists.refresh()
            assertEquals(1, lists.edits.pending(device.session, shelf).size)
            visible = true
            lists.refresh()
            assertTrue(lists.edits.pending(device.session, shelf).isEmpty())
            assertEquals(if (conflict) 1 else 0, device.calls.count { it.route.startsWith("DELETE") })
        }
    }
}
