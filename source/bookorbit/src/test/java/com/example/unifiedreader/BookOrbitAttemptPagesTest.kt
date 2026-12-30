package com.example.unifiedreader

import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookOrbitAttemptPagesTest {
    @Test
    fun pageTwoCompletesTwentyOneOnlyWithDistinctIdsAndStableTotal() = runTest {
        fun attempt(id: Int) = """{"bookId":1,"id":$id}"""
        for ((last, total) in listOf(21 to 21, 20 to 21, 21 to 22)) {
            OrbitReadingDevice { call ->
                assertEquals("GET books/1/reading-attempts", call.route)
                if ("page=2" in call.query) {
                    """{"page":2,"total":$total,"items":[${attempt(last)}]}"""
                } else {
                    """{"page":1,"total":21,"items":[${(1..20).joinToString { attempt(it) }}]}"""
                }
            }.use { device ->
                val result = device.server.withSession(device.session) { it.attemptsFor(1) }
                assertEquals(2, device.calls.size)
                if (last == 21 && total == 21) {
                    assertTrue(result.complete)
                    assertEquals(21, result.items.size)
                } else assertFalse(result.complete)
            }
        }
    }
}
