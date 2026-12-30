package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AdditionalUploadsTest {
    @Test
    fun onlyConfirmedBooksMoveToGoneAndEachListEditCounts() {
        val group = SyncSettingsSourceGroup(
            "BookOrbit", "Online", 2, 0, sourceType = SourceType.BOOKORBIT,
            items = listOf("gone", "hidden").map {
                SyncSettingsItemRow(it, artifactLabel = "Progress", stateLabel = "Queued", itemId = it)
            },
        )
        val state = SyncSettingsUiState(2, 2, sourceGroups = listOf(group))
        val extra = AdditionalUploads(
            SourceType.BOOKORBIT, setOf("gone"),
            listOf(ListUpload("hidden", "Sample shelf", true), ListUpload("hidden", "Want to read", false)),
        )
        val result = state.withAdditionalUploads(extra)
        assertEquals(3, result.pendingCount)
        assertEquals(2, result.queuedCount)
        assertEquals(1, result.failedCount)
        assertEquals("gone", result.goneItems.single().bookKey)
        assertEquals("hidden", result.sourceGroups.single().items.single().itemId)
        assertTrue(SyncSettingsUiState().withAdditionalUploads(extra).hasPending)
    }

    @Test
    fun highlightsCountAndUnavailableOnesKeepTheirOwnRevision() {
        var shown = emptyList<UploadRecord>()
        val extra = AdditionalUploads(
            SourceType.BOOKORBIT, setOf("gone"), emptyList(),
            highlights = listOf(UploadRecord("gone", "Sample old"), UploadRecord("live", "Sample new")),
            resolve = { rows, _ -> shown = rows },
        )
        val state = SyncSettingsUiState().withAdditionalUploads(extra)
        assertEquals(1, state.pendingCount)
        assertEquals(1, state.queuedCount)
        assertEquals("1 book needs your choice · 1 reading update waiting", state.uploadLabel(extra.source))
        assertEquals("Highlight", state.sourceGroups.single().items.single().artifactLabel)
        state.resolution()?.invoke(true)
        assertEquals(listOf(UploadRecord("gone", "Sample old")), shown)
    }

    @Test
    fun unavailableHighlightLeavesReadingForTheSameBookAlone() {
        var shown = emptyList<UploadRecord>()
        val extra = AdditionalUploads(
            SourceType.BOOKORBIT, emptySet(), emptyList(),
            highlights = listOf(UploadRecord("Sample", "Sample lost", unavailable = true), UploadRecord("Sample", "Sample new")),
            resolve = { rows, _ -> shown = rows },
        )
        val state = SyncSettingsUiState().withAdditionalUploads(extra)
        assertEquals("1 book needs your choice · 1 reading update waiting", state.uploadLabel(extra.source))
        assertEquals(1, state.goneItems.size)
        assertEquals(1, state.queuedCount)
        state.resolution()?.invoke(false)
        assertEquals("Sample lost", shown.single().revision)
    }

    @Test
    fun checkingListEditsDoesNotClaimSuccess() {
        val checking = AdditionalUploads(SourceType.BOOKORBIT, emptySet(), emptyList(), checking = true)
        val state = SyncSettingsUiState().withAdditionalUploads(checking)
        assertEquals("Checking uploads…", state.summaryLabel())
        assertEquals("Checking lists", state.detailLabel())
    }

    @Test
    fun confirmationRetainsOnlyTheDisplayedRevision() {
        var received = emptyList<UploadRecord>()
        val extra = AdditionalUploads(SourceType.BOOKORBIT, setOf("book"), emptyList(), resolve = { rows, _ -> received = rows })
        fun state(value: String): SyncSettingsUiState {
            val item = SyncSettingsItemRow("Sample", artifactLabel = "Progress", stateLabel = "Queued",
                itemId = "book", revision = value)
            val group = SyncSettingsSourceGroup("BookOrbit", "Online", 1, 0, items = listOf(item), sourceType = extra.source)
            return SyncSettingsUiState(1, 1, sourceGroups = listOf(group)).withAdditionalUploads(extra)
        }
        val confirmed = state("Sample first").resolution()
        state("Sample next")
        confirmed?.invoke(false)
        assertEquals(listOf(UploadRecord("book", "Sample first")), received)
        val only = state("Sample")
        assertEquals("1 book not available on BookOrbit now", only.summaryLabel())
        val other = only.goneItems.single().copy(bookKey = "other", revision = null)
        assertEquals("2 books unavailable now", only.copy(goneItems = only.goneItems + other).summaryLabel())
    }

    @Test
    fun listsAloneCannotEstablishUploadSuccess() {
        val extra = AdditionalUploads(SourceType.BOOKORBIT, emptySet(), emptyList())
        val state = SyncSettingsUiState(readingReady = false).withAdditionalUploads(extra)
        assertEquals("Checking uploads…", state.summaryLabel())
        assertEquals("Up to date", state.copy(readingReady = true).summaryLabel())
    }
}
