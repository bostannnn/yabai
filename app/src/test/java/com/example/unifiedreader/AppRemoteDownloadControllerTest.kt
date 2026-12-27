package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.seriesContainerId
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Test

class AppRemoteDownloadControllerTest {
    @Test
    fun `two hundred explicit issues need no membership lookups`() = runTest {
        val issues = List(200) { issue.copy(id = "issue$it") }
        val pool = downloadSeriesMembers(issues) { error("Unexpected lookup for ${it.id}") }
        assertEquals(emptyList<ReadableItem>(), pool)
    }

    @Test
    fun `a mixed batch looks up each selected container once`() = runTest {
        val first = issue.copy(id = seriesContainerId(SourceType.KAVITA, "one"))
        val second = issue.copy(id = seriesContainerId(SourceType.KAVITA, "two"))
        val calls = mutableListOf<String>()
        val pool = downloadSeriesMembers(listOf(issue, first, second, first)) {
            calls.add(it.id)
            listOf(issue)
        }
        assertEquals(listOf(first.id, second.id), calls)
        assertEquals(listOf(issue), pool)
    }

    private val issue = ReadableItem(
        "issue", SourceType.KAVITA, "library", remoteId = "42", remoteFileType = "one", title = "Issue", format = FormatType.CBZ,
    )
}
