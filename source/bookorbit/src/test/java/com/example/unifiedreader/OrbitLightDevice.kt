package com.example.unifiedreader

import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.feature.settings.ServerConnectionAction
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue

internal fun OrbitLists.catalog(reader: ReaderSessionStore = device.reader): BookOrbitCatalogSyncService {
    val sync = BookOrbitProgressSyncService(
        queue, reader, BookOrbitProgressUploads(reader, device.rows, queue, wanted),
        BookOrbitAttempts(device.rows, reader), device.rows, device.pusher,
        BookOrbitJournalPull(queue, device.rows), locks, wanted,
    )
    return BookOrbitCatalogSyncService(device.server, device.credentials, device.writer, reader, sync, shelves = store)
}

internal suspend fun OrbitReadingDevice.fastSync(
    service: BookOrbitCatalogSyncService = OrbitLists(this).catalog(),
): SourceSyncExecutionResult {
    val coordinator = AppBookOrbitCoordinator(service, credentials, RemoteSourceConnectivityPolicy())
    val source = AppBookOrbitRemoteSource(coordinator, credentials)
    val state = RemoteSourceConnectionUiState(orbit).withStoredSession(session)
    val ready = source.prepareRefresh(state) as RemoteSourcePreparation.Ready
    assertEquals(ServerConnectionAction.FastSync, source.libraryRefreshAction)
    calls.clear()
    return ready.executeSync(source.libraryRefreshAction, {}, {})
}

internal suspend fun OrbitReadingDevice.light(service: BookOrbitCatalogSyncService = OrbitLists(this).catalog()) {
    val hadMarks = session.changeMarks != null
    val result = fastSync(service)
    if (hadMarks) assertPullOnly()
    check(result is SourceSyncExecutionResult.Success)
}

internal fun OrbitReadingDevice.assertPullOnly() {
    // 3.14.0 exposes the two sorted reads only as @KeyReadSafe POST books/query.
    for (call in calls) {
        if (call.route == "POST books/query") {
            assertTrue(call.sortField() in setOf("updatedAt", "lastReadAt"))
            assertEquals(setOf("sort", "pagination"), call.json.keys)
        } else {
            assertEquals("GET", call.route.substringBefore(' '))
        }
    }
}

internal fun OrbitReadingDevice.details() = calls.mapNotNull { call ->
    call.route.removePrefix("GET books/").toIntOrNull()
}
