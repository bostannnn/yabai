package com.example.unifiedreader.feature.downloads

import com.example.unifiedreader.core.network.BodyProgress
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class TransferProgressTest {
    @Test
    fun samplesStayWithTheirEntryAndAreRemovedOnStop() = runTest {
        withTransferProgress("one", "book") {
            currentCoroutineContext()[BodyProgress]!!.report(512, 2048)
            assertEquals(0.25f, liveTransfers.value["one"]?.fraction)
            try {
                withTransferProgress("two", "other") {
                    currentCoroutineContext()[BodyProgress]!!.report(314, null)
                    assertNull(liveTransfers.value["two"]?.fraction)
                    assertEquals("314 B", liveTransfers.value["two"]?.label)
                    throw CancellationException("stopped")
                }
            } catch (_: CancellationException) {
                assertNull(liveTransfers.value["two"])
            }
            assertEquals("book", liveTransfers.value["one"]?.itemId)
        }
        assertNull(liveTransfers.value["one"])
        assertNull(currentCoroutineContext()[BodyProgress])
    }
}
