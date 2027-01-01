package com.example.unifiedreader

import com.example.unifiedreader.core.database.entity.toEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.toListRules
import com.example.unifiedreader.data.repository.CatalogBooks
import com.example.unifiedreader.feature.library.LibraryPerfLog
import com.example.unifiedreader.feature.library.LibraryStatusPerf
import com.example.unifiedreader.feature.lists.SmartListSpec
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.journal.JournalWriteQueue
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.shadows.ShadowLog

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppCatalogPerfTest {
    private val book = sampleItem(format = FormatType.EPUB).copy(sourceType = SourceType.BOOKORBIT)
    private val held = LibraryReadingStatus.ON_HOLD
    private val rows = listOf(book.toEntity(1L).toLibraryEntity())
    private val initial = AppUiState(selectedSource = book.sourceType)

    @Test
    fun coalescedRoomDeliveryKeepsBothTapsAndTheMappingInterval() {
        val first = write()
        val ready = LibraryPerfLog.startNanos()
        val second = write()
        AppCatalogPerf.map(rows, ready)
        assertLine("$first", "statusDbMs=", "daoReturnedAtMs=")
        assertLine("$first,$second", "collectorReadyAtMs=", "entitiesAtMs=", "commitToCatalogMs=", "flowWaitMs=", "mapMs=")
        assertFalse(lines().any { book.id in it || book.title in it })
    }

    @Test
    fun snapshotBreakdownFollowsTheMappedList() = runTest {
        val (op, _) = change()
        assertLine(op, "concatMs=", "cacheLoadMs=", "summariesMs=", "scopesMs=", "snapshotTotalMs=")
    }

    @Test
    fun collectorBreakdownFollowsTheSampleAcrossDispatchers() = runTest {
        val (op, _) = change()
        assertLine(op, "collectorWaitMs=", "importsMs=", "coverPruneMs=", "availabilityMergeMs=", "stateTransformMs=", "collectorTotalMs=")
    }

    @Test
    fun recomputeSplitsSchedulingFromDispatchAndContention() = runTest {
        val (op, _) = change()
        assertLine(op, "foreground", "scheduleWaitMs=", "defaultWaitMs=", "computerMutexWaitMs=", "derivedInputMs=")
        assertLine(op, "publishMs=", "publishedAtMs=")
    }

    @Test
    fun supersededBeforeLaunchStillReportsCancellationAgainstTheOldOperation() = runTest {
        val harness = AppCatalogTestHarness(this, emptyList())
        var state = harness.recomputeCoordinator.initialize(initial)
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        val op = write()
        val items = AppCatalogPerf.map(rows)
        update { it.copy(items = items) }
        update { initial }
        runCurrent()
        assertLine("$op", "foreground", "cancelled=1")
        assertFalse(lines().any { it.startsWith("status op=$op ") && "publishMs=" in it })
    }

    @Test
    fun shelvesDistinguishPreparationAndListsReportPublicationOnlyAfterComputation() = runTest {
        val (op, state) = change()
        assertLine(op, "foreground", "shelfResolveMs=", "shelvesComputeMs=")
        assertLine(op, "warmup", "shelfResolveMs=", "shelvesComputeMs=")
        val filter = LibraryFilterState(readingStatuses = setOf(LibraryReadingStatus.ON_HOLD))
        val smart = UserList(
            id = "smart", name = "Held", description = null, kind = UserListKind.Smart, order = UserListOrder.Title,
            hideFinished = false, createdAtEpochMillis = 1L, updatedAtEpochMillis = 1L, lastOpenedAtEpochMillis = 0L,
            entries = emptyList(), smart = SmartListSpec(filter.toListRules(book.sourceType)),
        )
        val snapshot = ListSnapshot(emptyList(), listOf(smart))
        val inputs = ListsCatalogInputs(snapshot, state.items, state.progressByItemId, emptySet(), emptySet())
        val result = inputs.catalogData()
        assertEquals(book.id, result.stored.single().entries.single().itemId)
        assertFalse(lines().any { "listsPublishedAtMs=" in it })
        var published: ListsCatalogData? = null
        result.publish {
            published = it
            assertFalse(lines().any { line -> "listsPublishedAtMs=" in line })
        }
        assertEquals(result, published)
        assertLine(op, "listsMs=", "smartListsMs=", "listsPublishedAtMs=")
    }

    @Test
    fun ordinaryFinishAndResetReachPublicationWithoutRoomOrReusingThePreviousTap() = runTest {
        val reader = FakeReaderSessionStore()
        val harness = AppCatalogTestHarness(this, listOf(book))
        val controller = AppLibraryReadStatusController(ApplyReadStatusChangeUseCase(ReaderSessionProgressStoreAdapter(reader)))
        val refresh = AppLibraryProgressRefreshCoordinator(
            AppLibraryStateAssembler(FakeLocalDocumentRepository(), emptyList()), reader, harness.dispatchers,
        )
        var state = harness.recomputeCoordinator.initialize(initial.copy(items = listOf(book)))
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        val callbacks = ReadStatusCallbacks { refresh.refresh(backgroundScope, { state }, update) {} }
        val writes = JournalWriteQueue(backgroundScope)
        for (finish in listOf(true, false)) {
            var op = ""
            LibraryStatusPerf.tap(1) {
                op = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf]).number.toString()
                controller.setReadStatus(listOf(book), finish, writes, backgroundScope, callbacks)
            }
            runCurrent()
            assertLine(op, "progressMs=")
            assertLine(op, "publishMs=", "publishedAtMs=")
        }
        assertFalse(lines().any { "mapMs=" in it })
    }

    @Test
    fun disablingLoggingLeavesSnapshotAndReducedStateIdentical() = runTest {
        fun observe(): Pair<AppCatalogSnapshot, AppUiState> {
            val items = AppCatalogPerf.map(rows)
            val snapshot = AppLibraryStateAssembler(FakeLocalDocumentRepository(), emptyList()).buildSnapshot(
                CatalogBooks(items), emptyList(), emptyMap(), emptyMap(),
                CatalogPresentation(emptyList(), hydratedCatalogSources(true, true), ThemeMode.FollowDevice),
            )
            val harness = AppCatalogTestHarness(this, items)
            harness.repository.emitStatuses(mapOf(book.id to held))
            var state = initial
            harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }) { state = it(state) }
            runCurrent()
            assertEquals(held, state.progressByItemId.getValue(book.id).setAside)
            return snapshot to state
        }
        val logged = observe()
        assertTrue(lines().any { it.startsWith("catalogue ") && "collectorWaitMs=" in it })
        val before = lines()
        LibraryPerfLog.recording = false
        try {
            assertEquals(logged, observe())
            assertEquals(before, lines())
        } finally {
            LibraryPerfLog.recording = true
        }
    }

    private fun TestScope.change(): Pair<String, AppUiState> {
        val harness = AppCatalogTestHarness(this, listOf(book))
        var state = harness.recomputeCoordinator.initialize(initial)
        val update = harness.recomputingUpdater(backgroundScope, { state }) { state = it }
        harness.coordinator(emptyList()).observeCatalog(backgroundScope, { state }, update)
        runCurrent()
        val op = write()
        harness.repository.emitStatuses(mapOf(book.id to held))
        runCurrent()
        assertEquals(held, state.displayReadingStatusByItemId[book.id])
        harness.recomputeCoordinator.warmup.start(this)
        advanceUntilIdle()
        return "$op" to state
    }

    private fun write(): Long {
        var op = 0L
        LibraryStatusPerf.tap(1) {
            val tap = checkNotNull(LibraryStatusPerf.context[LibraryStatusPerf])
            op = tap.number
            tap.database(1) {}
        }
        return op
    }

    private fun lines() = ShadowLog.getLogsForTag("LibraryPerf").map { it.msg.orEmpty() }

    private fun assertLine(op: String, vararg fields: String) {
        val matches = lines().filter { it.startsWith("status op=$op ") }
        fun measured(line: String, field: String): Boolean {
            if (!field.endsWith("Ms=")) return field in line
            val values = line.substringAfter(" $field", "").substringBefore(' ').split(',')
            val perWrite = field == "commitToCatalogMs=" || field == "flowWaitMs="
            val expected = if (perWrite) op.split(',').size else 1
            return values.size == expected && values.all { (it.toDoubleOrNull() ?: -1.0) >= 0.0 }
        }
        assertTrue(matches.joinToString("\n"), matches.any { line -> fields.all { measured(line, it) } })
    }
}
