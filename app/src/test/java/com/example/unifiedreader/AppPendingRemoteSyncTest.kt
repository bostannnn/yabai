package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LocatorType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.data.repository.RemoteSyncArtifact
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.settings.RemoteSourceConnectionUiState
import com.example.unifiedreader.journal.ItemJournalEntry
import com.example.unifiedreader.journal.JournalMediaType
import com.example.unifiedreader.journal.JournalReadingEvent
import com.example.unifiedreader.journal.JournalReadingEventType
import com.example.unifiedreader.journal.JournalReadingSession
import com.example.unifiedreader.journal.JournalSnapshot
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class AppPendingRemoteSyncTest {
    private val inLibrary = grimmoryBook(id = "grimmory:item:1", title = "Still here")

    @Test
    fun everyStateForRowsKeysAndRetryFingerprints() {
        val book = inLibrary.copy(id = "bookorbit:item:1", sourceType = SourceType.BOOKORBIT)
        for (state in SyncState.entries) {
            val expected = when (state) {
                SyncState.DIRTY -> AppPendingRemoteSyncItemState.QUEUED
                SyncState.FAILED -> AppPendingRemoteSyncItemState.FAILED
                SyncState.CLEAN, SyncState.SYNCING, SyncState.LOCAL_ONLY -> null
            }
            val position = progress(book.id, state)
            val attempt = JournalReadingEvent(
                "finish", book.id, book.sourceType, book.libraryId, book.title, null, book.kind, book.format,
                JournalReadingEventType.FINISHED, 0.0, 1.0, null, null, null, 123L, syncState = state,
            )
            val review = entry(book.id, state).copy(sourceType = book.sourceType)
            val sitting = session("time", book.id, state).copy(sourceType = book.sourceType)
            val journal = JournalSnapshot(listOf(attempt), listOf(sitting), listOf(review))
            val positions = mapOf(book.id to position)
            val rows = buildPendingRemoteSyncSummary(positions, journal, listOf(book), emptyMap(), emptyMap())
                .groups.flatMap { it.items }
            val revisions = listOf(position, attempt, review, sitting).filter { expected != null }
            assertEquals(state.name, revisions.toSet(), rows.map { it.revision }.toSet())
            assertEquals(state.name, revisions.map { expected }, rows.map { it.state })
            val keys = listOf(
                PendingRemoteSyncKey(RemoteSyncArtifact.JOURNAL_ENTRY, book.id, state.name, 123L),
                PendingRemoteSyncKey(RemoteSyncArtifact.JOURNAL_ENTRY, book.id, state.name, 300L),
                PendingRemoteSyncKey(RemoteSyncArtifact.PROGRESS, book.id, state.name, 1_000L),
                PendingRemoteSyncKey(RemoteSyncArtifact.READING_SESSION, book.id, state.name, 200L),
            ).filter { expected != null }
            assertEquals(state.name, keys, pendingSyncKeys(positions, journal))
            assertEquals(
                state.name, keys.map { AppRemoteArtifactAutoFlushKey(it.artifact, it.itemId, it.updatedAtEpochMillis) },
                pendingRemoteArtifactAutoFlushKeys(positions, journal),
            )
            val unsupported = JournalSnapshot(events = listOf(attempt.copy(sourceType = SourceType.GRIMMORY)))
            assertTrue(pendingJournalKeys(unsupported).isEmpty())
            assertFalse(buildPendingRemoteSyncSummary(emptyMap(), unsupported, listOf(book), emptyMap(), emptyMap()).hasPending)
            val local = journal.copy(
                events = emptyList(), entries = listOf(review.copy(sourceType = SourceType.LOCAL)),
                sessions = listOf(sitting.copy(sourceType = SourceType.LOCAL)),
            )
            val catalog = listOf(book.copy(sourceType = SourceType.LOCAL))
            assertFalse(buildPendingRemoteSyncSummary(positions, local, catalog, emptyMap(), emptyMap()).hasPending)
            assertEquals(keys.drop(1), pendingSyncKeys(positions, local))
        }
    }

    @Test
    fun missingPositionsCanRequireAChoiceWithoutAnUploadKey() {
        for (source in listOf(SourceType.KAVITA, SourceType.GRIMMORY, SourceType.BOOKORBIT)) {
            val id = "${source.name.lowercase()}:item:2"
            val visible = inLibrary.copy(id = "${source.name.lowercase()}:item:1", sourceType = source)
            for (state in SyncState.entries) {
                val positions = mapOf(id to progress(id, state))
                fun summary(loaded: Boolean) = buildPendingRemoteSyncSummary(
                    positions, JournalSnapshot(), listOf(visible), emptyMap(), emptyMap(), isCatalogComplete = loaded,
                )
                val expected = when (state) {
                    SyncState.CLEAN -> null
                    SyncState.FAILED -> AppPendingRemoteSyncItemState.FAILED
                    SyncState.DIRTY -> AppPendingRemoteSyncItemState.QUEUED
                    SyncState.LOCAL_ONLY, SyncState.SYNCING ->
                        AppPendingRemoteSyncItemState.QUEUED.takeUnless { source == SourceType.BOOKORBIT }
                }
                val loaded = summary(true)
                val states = listOfNotNull(expected)
                assertEquals(states, summary(false).groups.flatMap { it.items }.map { it.state })
                assertEquals(states.filter { source != SourceType.BOOKORBIT }, loaded.goneItems.map { it.state })
                assertEquals(states.filter { source == SourceType.BOOKORBIT }, loaded.groups.flatMap { it.items }.map { it.state })
                assertEquals(state in setOf(SyncState.DIRTY, SyncState.FAILED), pendingProgressKeys(positions).isNotEmpty())
            }
        }
    }

    @Test
    fun `each unsent position alone needs a choice until resolved and is never reported as uploaded`() {
        for (state in SyncState.entries.filterNot { it == SyncState.CLEAN }) {
            val position = progress(GoneId, state)
            val settings = buildPendingRemoteSyncSummary(
                mapOf(GoneId to position), JournalSnapshot(), listOf(inLibrary), emptyMap(), emptyMap(), isCatalogComplete = true,
            ).toSyncSettingsUiState(emptyList())

            assertEquals(1, settings.goneBookCount)
            assertEquals(GoneId, settings.goneItems.single().bookKey)
            assertFalse(settings.hasPending)
        }
    }

    @Test
    fun `a failed review alone keeps Settings from reporting everything uploaded`() {
        val review = entry(GoneId, SyncState.FAILED).copy(rating = null, reviewText = "Unsent")
        val settings = buildPendingRemoteSyncSummary(
            emptyMap(), JournalSnapshot(entries = listOf(review)), listOf(inLibrary), emptyMap(), emptyMap(), isCatalogComplete = true,
        ).toSyncSettingsUiState(emptyList())

        assertEquals(1, settings.goneBookCount)
        assertEquals(GoneId, settings.goneItems.single().bookKey)
    }

    @Test
    fun uploadsForHiddenBooksStayCounted() {
        val visible = inLibrary.copy(id = "bookorbit:item:1", sourceType = SourceType.BOOKORBIT)
        val hidden = "bookorbit:item:2"
        val summary = buildPendingRemoteSyncSummary(
            mapOf(hidden to progress(hidden)),
            JournalSnapshot(entries = listOf(entry(hidden).copy(sourceType = SourceType.BOOKORBIT))),
            listOf(visible), emptyMap(), emptyMap(), isCatalogComplete = true,
        )
        assertEquals(2, summary.totalCount)
        assertTrue(summary.goneItems.isEmpty())
    }

    @Test
    fun pendingAttemptAloneAppearsInSummaryAndTriggersAnUpload() {
        val book = inLibrary.copy(id = "bookorbit:item:1", sourceType = SourceType.BOOKORBIT)
        val event = JournalReadingEvent(
            "finish", book.id, book.sourceType, book.libraryId, book.title, null, book.kind, book.format,
            JournalReadingEventType.FINISHED, 0.0, 1.0, null, null, null, 123L, syncState = SyncState.DIRTY,
        )
        val snapshot = JournalSnapshot(events = listOf(event))
        val summary = buildPendingRemoteSyncSummary(emptyMap(), snapshot, listOf(book), emptyMap(), emptyMap())
        assertEquals(1, summary.queuedCount)
        assertEquals(event.id, summary.groups.single().items.single().artifactInstanceId)
        val key = pendingRemoteArtifactAutoFlushKeys(emptyMap(), snapshot).single()
        assertEquals(RemoteSyncArtifact.JOURNAL_ENTRY, key.artifact)
        assertEquals(book.id, key.itemId)
        assertEquals(123L, key.updatedAtEpochMillis)
    }

    @Test
    fun `uploads for a book gone from a loaded library leave the queue for the gone list`() {
        val summary = buildPendingRemoteSyncSummary(
            progressByItemId = mapOf(
                inLibrary.id to progress(inLibrary.id),
                GoneId to progress(GoneId),
            ),
            journalSnapshot = JournalSnapshot(
                sessions = listOf(session(id = "local:gone:1", itemId = GoneId), session(id = "local:gone:2", itemId = GoneId)),
                entries = listOf(entry(itemId = GoneId)),
            ),
            catalogItems = listOf(inLibrary),
            reachabilityBySource = emptyMap(),
            attemptsBySource = emptyMap(),
            isCatalogComplete = true,
        )

        assertEquals(1, summary.totalCount)
        assertEquals(listOf(inLibrary.id), summary.groups.single().items.map(AppPendingRemoteSyncItem::itemId))
        assertEquals(setOf(GoneId), summary.goneItemIds)
        assertEquals(
            listOf(RemoteSyncArtifact.PROGRESS, RemoteSyncArtifact.JOURNAL_ENTRY, RemoteSyncArtifact.READING_SESSION, RemoteSyncArtifact.READING_SESSION),
            summary.goneItems.map(AppPendingRemoteSyncItem::artifact).sorted(),
        )
        // Progress names no book: it takes the journal's title.
        assertTrue(summary.goneItems.all { item -> item.itemTitle == "Moths of Lisbon" && item.sourceType == SourceType.GRIMMORY })
    }

    @Test
    fun `a cached catalogue alone does not enable Discard for reading time`() {
        val snapshot = JournalSnapshot(sessions = listOf(session("local:previous", GoneId)))
        val summary = buildPendingRemoteSyncSummary(
            emptyMap(), snapshot, listOf(inLibrary), emptyMap(), emptyMap(), isCatalogComplete = true,
        )
        assertNull(summary.toSyncSettingsUiState(emptyList()).goneItems.single().revision)
        val ready = RemoteSourceConnectionUiState(SourceType.GRIMMORY, fullSyncThisRun = true)
        val settings = summary.toSyncSettingsUiState(emptyList(), mapOf(ready.source to ready))
        assertEquals(snapshot.sessions.single(), settings.goneItems.single().revision)
    }

    @Test
    fun `a partial Kavita catalogue cannot supply a discard revision`() {
        val other = inLibrary.copy(id = "kavita:item:1", sourceType = SourceType.KAVITA)
        val id = "kavita:item:2"
        val summary = buildPendingRemoteSyncSummary(
            mapOf(id to progress(id)), JournalSnapshot(), listOf(other), emptyMap(), emptyMap(), isCatalogComplete = true,
        )
        assertNull(summary.toSyncSettingsUiState(emptyList()).goneItems.single().revision)
    }

    @Test
    fun `stale Settings rows cannot carry a progress deletion across a refresh`() {
        val pending = mapOf(GoneId to progress(GoneId))
        val ready = RemoteSourceConnectionUiState(SourceType.GRIMMORY, fullSyncThisRun = true)
        fun settings(catalog: List<ReadableItem>) = buildPendingRemoteSyncSummary(
            pending, JournalSnapshot(), catalog, emptyMap(), emptyMap(), isCatalogComplete = true,
        ).toSyncSettingsUiState(emptyList(), mapOf(ready.source to ready))

        val before = settings(listOf(inLibrary))
        val after = settings(listOf(inLibrary, inLibrary.copy(id = GoneId)))
        assertEquals(GoneId, after.sourceGroups.single().items.single().itemId)
        assertEquals(pending[GoneId], before.goneItems.single().revision)
        assertTrue(after.goneItems.isEmpty())
    }

    @Test
    fun `a pending rating carries the displayed review through confirmation after full sync`() {
        val synced = entry(GoneId, SyncState.CLEAN).copy(reviewText = "Saved review", remoteReviewNoteId = "note")
        val snapshot = JournalSnapshot(entries = listOf(synced.copy(rating = 5, syncState = SyncState.DIRTY)))
        val summary = buildPendingRemoteSyncSummary(
            emptyMap(), snapshot, listOf(inLibrary), emptyMap(), emptyMap(), isCatalogComplete = true,
        )
        val ready = RemoteSourceConnectionUiState(SourceType.GRIMMORY, fullSyncThisRun = true)
        val settings = summary.toSyncSettingsUiState(emptyList(), mapOf(ready.source to ready))
        assertEquals(snapshot.entries.single(), settings.goneItems.single().revision)
    }

    @Test
    fun `missing progress stays alongside its session while the library is still loading`() {
        val summary = buildPendingRemoteSyncSummary(
            progressByItemId = mapOf(GoneId to progress(GoneId)),
            journalSnapshot = JournalSnapshot(sessions = listOf(session(id = "local:gone:1", itemId = GoneId))),
            catalogItems = listOf(inLibrary),
            reachabilityBySource = emptyMap(),
            attemptsBySource = emptyMap(),
            isCatalogComplete = false,
        )

        assertTrue(summary.goneItems.isEmpty())
        val items = summary.groups.single().items
        assertEquals(setOf(RemoteSyncArtifact.PROGRESS, RemoteSyncArtifact.READING_SESSION), items.map { it.artifact }.toSet())
        assertTrue(items.all { it.itemTitle == "Moths of Lisbon" })
        assertFalse(summary.readingReady)
    }

    @Test
    fun `missing Grimmory progress still counts when only Kavita has books`() {
        val summary = buildPendingRemoteSyncSummary(
            progressByItemId = mapOf(GoneId to progress(GoneId)),
            journalSnapshot = JournalSnapshot(sessions = listOf(session(id = "local:gone:1", itemId = GoneId))),
            catalogItems = listOf(inLibrary.copy(id = "kavita:item:9", sourceType = SourceType.KAVITA)),
            reachabilityBySource = emptyMap(),
            attemptsBySource = emptyMap(),
            isCatalogComplete = true,
        )

        assertTrue(summary.goneItems.isEmpty())
        assertEquals(2, summary.totalCount)
    }

    @Test
    fun `failed Kavita progress alone stays waiting in an empty catalogue`() {
        val id = "kavita:item:2"
        val summary = buildPendingRemoteSyncSummary(
            mapOf(id to progress(id, SyncState.FAILED)), JournalSnapshot(), emptyList(),
            emptyMap(), emptyMap(), isCatalogComplete = true,
        )
        assertTrue(summary.goneItems.isEmpty())
        assertEquals(1, summary.failedCount)
        assertEquals(SourceType.KAVITA, summary.groups.single().sourceType)
        assertEquals(id, summary.groups.single().items.single().itemId)
    }

    @Test
    fun `an empty queue cannot show up to date before the catalogue check finishes`() {
        fun settings(complete: Boolean) = buildPendingRemoteSyncSummary(
            emptyMap(), JournalSnapshot(), emptyList(), emptyMap(), emptyMap(), isCatalogComplete = complete,
        ).toSyncSettingsUiState(emptyList())

        assertFalse(settings(false).readingReady)
        assertTrue(settings(true).readingReady)
    }

    @Test
    fun `kept uploads are neither waiting nor gone`() {
        val summary = buildPendingRemoteSyncSummary(
            progressByItemId = mapOf(GoneId to progress(GoneId, syncState = SyncState.CLEAN)),
            journalSnapshot = JournalSnapshot(
                sessions = listOf(session(id = "local:gone:1", itemId = GoneId, syncState = SyncState.LOCAL_ONLY)),
                entries = listOf(entry(itemId = GoneId, syncState = SyncState.LOCAL_ONLY)),
            ),
            catalogItems = listOf(inLibrary),
            reachabilityBySource = emptyMap(),
            attemptsBySource = emptyMap(),
            isCatalogComplete = true,
        )

        assertTrue(summary.goneItems.isEmpty())
        assertEquals(0, summary.totalCount)
    }
}

private const val GoneId = "grimmory:item:2"

private fun grimmoryBook(id: String, title: String) = ReadableItem(
    id = id,
    sourceType = SourceType.GRIMMORY,
    libraryId = "grimmory:library:1",
    remoteId = id.substringAfterLast(':'),
    title = title,
    format = FormatType.EPUB,
)

private fun progress(itemId: String, syncState: SyncState = SyncState.DIRTY) = ReaderProgressSnapshot(
    itemId = itemId,
    locatorType = LocatorType.PERCENT,
    percent = 0.4,
    syncState = syncState,
    updatedAtEpochMillis = 1_000L,
)

private fun session(id: String, itemId: String, syncState: SyncState = SyncState.DIRTY) = JournalReadingSession(
    id = id,
    itemId = itemId,
    sourceType = SourceType.GRIMMORY,
    libraryId = "grimmory:library:1",
    itemTitle = "Moths of Lisbon",
    coverUrl = null,
    itemKind = ReadableItemKind.BOOK,
    format = FormatType.EPUB,
    mediaType = JournalMediaType.BOOK,
    startedAtEpochMillis = 100L,
    endedAtEpochMillis = 200L,
    durationMillis = 100L,
    fromPercent = null,
    toPercent = null,
    fromPage = null,
    toPage = null,
    pageCount = null,
    syncState = syncState,
)

private fun entry(itemId: String, syncState: SyncState = SyncState.DIRTY) = ItemJournalEntry(
    itemId = itemId,
    sourceType = SourceType.GRIMMORY,
    libraryId = "grimmory:library:1",
    itemTitle = "Moths of Lisbon",
    coverUrl = null,
    itemKind = ReadableItemKind.BOOK,
    format = FormatType.EPUB,
    rating = 4,
    reviewText = "",
    reviewedAtEpochMillis = null,
    updatedAtEpochMillis = 300L,
    syncState = syncState,
)
