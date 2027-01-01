package com.example.unifiedreader.feature.reader.comics

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.currentTime
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class ComicPreviewRetryTest {
    @Test
    fun `an unavailable preview is asked for once more after a pause`() = runTest {
        var calls = 0

        val result = loadPreviewWithOneRetry {
            calls += 1
            ComicPagePreviewResult.Unavailable
        }

        assertEquals(ComicPagePreviewResult.Unavailable, result)
        assertEquals(2, calls)
        assertEquals(300L, currentTime)
    }
}
