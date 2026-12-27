package com.example.unifiedreader

import com.example.unifiedreader.core.common.AppDispatchers
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AppSeriesDownloadSizeTest {
    @Test
    fun `only Kavita batches ask the server for a size`() = runTest {
        val dispatchers = AppDispatchers(default = StandardTestDispatcher(testScheduler))
        val store = FakeKavitaCredentialStore(
            KavitaStoredSession(
                displayName = "Kavita",
                baseUrl = "https://kavita.example",
                username = "reader",
                accessToken = "access",
                refreshToken = null,
                apiKey = null,
            ),
        )
        var calls = 0
        val factory = KavitaApiFactory {
            calls++
            error("Offline")
        }
        val sizes = AppSeriesDownloadSize(KavitaSeriesDownloadSize(factory, store, dispatchers), dispatchers)
        val issue = ReadableItem("item", SourceType.KAVITA, "library", remoteId = "42", title = "Issue", format = FormatType.CBZ)
        val book = issue.copy(sourceType = SourceType.GRIMMORY, format = FormatType.EPUB)
        assertNull(sizes.of(emptyList()))
        assertNull(sizes.of(listOf(book)))
        assertNull(sizes.of(listOf(book.copy(sourceType = SourceType.LOCAL))))
        assertNull(sizes.of(listOf(issue, book)))
        assertEquals(0, calls)
        assertNull(sizes.of(listOf(issue)))
        assertEquals(1, calls)
    }

    @Test
    fun `small downloads never say zero megabytes`() {
        assertEquals("Under 1 MB", downloadSizeLabel(999_999))
        assertEquals("About 5 MB", downloadSizeLabel(1_000_000))
        assertEquals("About 5 MB", downloadSizeLabel(7_499_999))
        assertEquals("About 10 MB", downloadSizeLabel(7_500_000))
    }

    @Test
    fun `estimates round to five then ten decimal megabytes`() {
        assertEquals("About 95 MB", downloadSizeLabel(94_000_000))
        assertEquals("About 100 MB", downloadSizeLabel(99_000_000))
        assertEquals("About 100 MB", downloadSizeLabel(104_999_999))
        assertEquals("About 110 MB", downloadSizeLabel(105_000_000))
        assertEquals("About 240 MB", downloadSizeLabel(242_000_000))
    }

    @Test
    fun `large downloads use tenths of a gigabyte`() {
        assertEquals("About 990 MB", downloadSizeLabel(994_000_000))
        assertEquals("About 1.0 GB", downloadSizeLabel(1_000_000_000))
        assertEquals("About 1.2 GB", downloadSizeLabel(1_160_000_000))
        assertEquals("About 4.3 GB", downloadSizeLabel(4_300_000_000))
    }
}
