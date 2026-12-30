package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.Library
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class LibraryPickerRefreshTest {
    @Test
    fun eachOpenShowsCacheWhileRefreshingAndFailureKeepsIt() {
        val cached = listOf(Library("1", SourceType.BOOKORBIT, "Sample library"))
        repeat(2) {
            val request = LibraryPickerRequest(cached)
            assertTrue(request.shouldLoad(refresh = true))
            assertEquals(cached, request.libraries)
            assertEquals(request, request.refreshed(null))
            assertEquals(request, LibraryPickerRequest(emptyList()).refreshed(null, cached))
            assertEquals(emptyList<Library>(), request.refreshed(emptyList()).libraries)
        }
    }
}
