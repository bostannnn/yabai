package com.example.unifiedreader.feature.library

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test

class LibraryStatusPerfTest {
    @Test
    fun `coalesced writes keep both operations and a failed write cannot label the next emission`() {
        val operations = mutableListOf<Long>()
        repeat(2) {
            LibraryStatusPerf.tap(1) {
                val tap = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf])
                operations.add(tap.number)
                tap.database(1) {}
            }
        }
        LibraryStatusPerf.tap(1) {
            val tap = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf])
            tap.endWrite(tap.beginWrite(), rows = 1, success = false)
        }
        val writes = LibraryStatusPerf.writesAt(System.nanoTime())
        assertEquals(operations, writes.map { it.operation })
        assertEquals(0, LibraryStatusPerf.writesAt(System.nanoTime()).size)
    }

    @Test
    fun `each tap gets a separate coroutine element and releases it after dispatch`() {
        LibraryStatusPerf.tap(1) {
            val first = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf])
            LibraryStatusPerf.tap(2) {
                val second = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf])
                assertNotEquals(first.number, second.number)
            }
            assertSame(first, LibraryStatusPerf.context[LibraryStatusPerf])
        }
        assertNull(LibraryStatusPerf.context[LibraryStatusPerf])
    }
}
