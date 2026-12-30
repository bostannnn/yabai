package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceConnectivityState
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.resolveLibraryFilterPanels
import com.example.unifiedreader.ui.components.AppStatusTone
import java.util.Calendar
import java.util.Locale
import org.junit.Assert.assertEquals
import org.junit.Test

class SettingsHubLabelsTest {
    @Test
    fun uploadWarningOutranksSuccessfulCatalogTime() {
        val state = RemoteSourceConnectionUiState(source = SourceType.BOOKORBIT, hasStoredSession = true, uploadWarning = "Paused")
        assertEquals(
            SourceHubStatus("Uploads paused", AppStatusTone.Problem),
            remoteSourceHubStatus(state, SourceConnectivityState.Online, NOW),
        )
    }

    @Test
    fun `source status follows the stored session and connectivity`() {
        val connected = RemoteSourceConnectionUiState(source = SourceType.KAVITA, hasStoredSession = true)
        assertEquals(
            SourceHubStatus("Not connected", AppStatusTone.Neutral),
            remoteSourceHubStatus(RemoteSourceConnectionUiState(
                SourceType.KAVITA,
            ), SourceConnectivityState.Online, lastSyncedAtEpochMillis = null),
        )
        assertEquals(
            SourceHubStatus("Connected", AppStatusTone.Good),
            remoteSourceHubStatus(connected, SourceConnectivityState.Unknown, lastSyncedAtEpochMillis = null),
        )
        assertEquals(
            SourceHubStatus("Offline", AppStatusTone.Neutral),
            remoteSourceHubStatus(connected, SourceConnectivityState.Offline, lastSyncedAtEpochMillis = NOW),
        )
        assertEquals(
            SourceHubStatus("Checking", AppStatusTone.Neutral),
            remoteSourceHubStatus(connected, SourceConnectivityState.Checking, lastSyncedAtEpochMillis = NOW),
        )
    }

    @Test
    fun `a connected source says when it last synced`() {
        val connected = RemoteSourceConnectionUiState(source = SourceType.KAVITA, hasStoredSession = true)
        val today = Calendar.getInstance(Locale.US).apply { timeInMillis = NOW; set(Calendar.HOUR_OF_DAY, 9); set(Calendar.MINUTE, 12) }
        assertEquals(
            SourceHubStatus("Synced 09:12", AppStatusTone.Good),
            remoteSourceHubStatus(connected, SourceConnectivityState.Online, today.timeInMillis, nowEpochMillis = NOW),
        )
        assertEquals(
            "Synced yesterday",
            remoteSourceHubStatus(connected, SourceConnectivityState.Online, today.timeInMillis - DAY, nowEpochMillis = NOW).label,
        )
    }

    @Test
    fun `an active action wins over the stored state`() {
        assertEquals(
            "Connecting",
            remoteSourceHubStatus(
                RemoteSourceConnectionUiState(
                    source = SourceType.GRIMMORY,
                    isConnecting = true,
                    activeAction = ServerConnectionAction.Connect,
                ),
                SourceConnectivityState.Online,
                lastSyncedAtEpochMillis = null,
            ).label,
        )
        assertEquals(
            "Syncing",
            remoteSourceHubStatus(
                RemoteSourceConnectionUiState(
                    source = SourceType.GRIMMORY,
                    hasStoredSession = true,
                    isConnecting = true,
                    activeAction = ServerConnectionAction.FastSync,
                ),
                SourceConnectivityState.Online,
                lastSyncedAtEpochMillis = NOW,
            ).label,
        )
    }

    @Test
    fun `sync summary reads as a status line`() {
        assertEquals("Up to date", SyncSettingsUiState().summaryLabel())
        assertEquals("1 item waiting to upload", SyncSettingsUiState(pendingCount = 1, queuedCount = 1).summaryLabel())
        assertEquals("3 items waiting to upload", SyncSettingsUiState(pendingCount = 3, failedCount = 1, queuedCount = 2).summaryLabel())
        assertEquals("1 failed, 2 queued", SyncSettingsUiState(pendingCount = 3, failedCount = 1, queuedCount = 2).detailLabel())
    }

    @Test
    fun `removed books count once each alongside retryable uploads`() {
        val gone = listOf(
            goneItem("grimmory:item:2", "Moths of Lisbon", "Progress"),
            goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
            goneItem("grimmory:item:5", "A Field Guide to Fog", "Rating or review"),
        )
        val uploads = SyncSettingsUiState(goneItems = gone)
        assertEquals("2 books no longer in your library", uploads.summaryLabel())
        assertEquals("2 books need your choice", uploads.uploadLabel(SourceType.GRIMMORY))
        assertEquals(null, uploads.uploadLabel(SourceType.BOOKORBIT))
        assertEquals("1 book no longer in your library", SyncSettingsUiState(goneItems = gone.take(2)).summaryLabel())
        val mixed = SyncSettingsUiState(pendingCount = 1, queuedCount = 1, goneItems = gone)
        assertEquals("3 changes waiting", mixed.summaryLabel())
        assertEquals("3 waiting", mixed.headerLabel())
    }

    @Test
    fun `a gone book is one row with what it held`() {
        val rows = SyncSettingsUiState(
            goneItems = listOf(
                goneItem("grimmory:item:2", "Moths of Lisbon", "Progress"),
                goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
                goneItem("grimmory:item:2", "Moths of Lisbon", "Reading session"),
                goneItem("grimmory:item:5", "A Field Guide to Fog", "Rating or review"),
            ),
        ).goneRows()

        assertEquals(
            listOf(
                SyncQueueRow("Moths of Lisbon", "Grimmory · Progress, 2 reading sessions", false, "grimmory:item:2"),
                SyncQueueRow("A Field Guide to Fog", "Grimmory · Rating or review", false, "grimmory:item:5"),
            ),
            rows,
        )
    }

    @Test
    fun `drawer order summary is the order itself`() {
        assertEquals("Grimmory, Kavita", drawerOrderSummary(listOf(SourceType.GRIMMORY, SourceType.KAVITA)))
        assertEquals("The order of your sources", drawerOrderSummary(emptyList()))
    }

    @Test
    fun `filter chips summary counts each library's filters in the sources' order`() {
        val kavitaDefault = resolveLibraryFilterPanels(SourceType.KAVITA, preferredPanels = null).size
        val local = resolveLibraryFilterPanels(SourceType.LOCAL, preferredPanels = null).take(2)
        assertEquals(
            "$kavitaDefault in Kavita, 2 in Local",
            filterChipsSummary(listOf(SourceType.KAVITA, SourceType.LOCAL), mapOf(SourceType.LOCAL to local)),
        )
    }

    @Test
    fun `the covers row says the job, what failed, how it went, or what it is for`() {
        assertEquals("1 cover didn't download", failedCoversTitle(1))
        val failed = CoverPreloadUiState(result = CoverPreloadSummary(loaded = 34, total = 36, failedTitles = 2))
        assertEquals(CoversLine("2 covers didn't download", isProblem = true), coversLine(failed))
        assertEquals(CoversLine("3 of 36 covers"), coversLine(failed.copy(isRunning = true, progressLabel = "3 of 36 covers")))
        assertEquals(
            CoversLine("36 of 36 loaded in the last run"),
            coversLine(CoverPreloadUiState(result = CoverPreloadSummary(36, 36, 0), message = "Preloaded 36 covers.")),
        )
        assertEquals(
            CoversLine("Storage is full", isProblem = true),
            coversLine(CoverPreloadUiState(message = "Storage is full", isError = true)),
        )
        assertEquals(CoversLine("Keep covers here for browsing offline"), coversLine(CoverPreloadUiState()))
    }

    @Test
    fun `the server row names the account and the backup address`() {
        assertEquals(
            "reader · backup books.example.com:5000",
            serverAccountLine(RemoteSourceConnectionUiState(
                source = SourceType.KAVITA,
                username = "reader",
                backupBaseUrl = "http://books.example.com:5000/",
            )),
        )
        assertEquals(null, serverAccountLine(RemoteSourceConnectionUiState(source = SourceType.KAVITA, username = "", backupBaseUrl = "")))
    }

    @Test
    fun hubUsesFullSyncTimeAfterALightRefresh() {
        val state = RemoteSourceConnectionUiState(SourceType.BOOKORBIT, hasStoredSession = true, lastFullSyncAt = NOW - DAY)
        assertEquals(
            SourceHubStatus("Full sync yesterday", AppStatusTone.Good),
            remoteSourceHubStatus(state, SourceConnectivityState.Online, NOW, NOW),
        )
    }

    @Test
    fun librarySyncCountsReadingAndListChanges() {
        val connection = RemoteSourceConnectionUiState(source = SourceType.BOOKORBIT, hasStoredSession = true)
        val reading = SyncSettingsItemRow("Sample", artifactLabel = "Progress", stateLabel = "Queued", itemId = "book")
        val group = SyncSettingsSourceGroup("BookOrbit", "Online", 1, 0, items = listOf(reading), sourceType = connection.source)
        val uploads = SyncSettingsUiState(1, 1, sourceGroups = listOf(group), readingReady = true).withAdditionalUploads(
            AdditionalUploads(connection.source, emptySet(), listOf(ListUpload("book", "Sample shelf", true))),
        )
        val status = remoteSourceHubStatus(connection, SourceConnectivityState.Online, NOW, NOW, uploads)
        val synced = "Synced ${formatSettingsShortMoment(NOW, NOW)}"
        val waiting = "1 reading update waiting · 1 list change unconfirmed"
        assertEquals(SourceHubStatus("$synced · $waiting", AppStatusTone.Neutral), status)
        val refreshed = connection.copy(lastFullSyncAt = NOW - DAY)
        val afterRefresh = remoteSourceHubStatus(refreshed, SourceConnectivityState.Online, NOW, NOW, uploads)
        assertEquals("Full sync yesterday · $waiting", afterRefresh.label)
        val checking = uploads.copy(readingReady = false)
        assertEquals(
            SourceHubStatus("Checking uploads…", AppStatusTone.Neutral),
            remoteSourceHubStatus(connection, SourceConnectivityState.Online, NOW, uploads = checking),
        )
    }
}

private const val DAY = 24L * 60 * 60 * 1000

// A fixed noon, so "today" and "yesterday" never straddle midnight.
private val NOW = Calendar.getInstance(Locale.US).apply {
    set(2026, Calendar.NOVEMBER, 6, 12, 0, 0)
}.timeInMillis

private fun goneItem(bookKey: String, title: String, artifact: String) = SyncSettingsGoneItem(
    bookKey = bookKey,
    title = title,
    sourceLabel = "Grimmory",
    artifactLabel = artifact,
)
