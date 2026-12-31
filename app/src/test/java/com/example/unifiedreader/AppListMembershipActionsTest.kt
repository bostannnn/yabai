package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.ListBookChange
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.RoomListPreferencesStore
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.ServerWantToRead
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.WantToReadChanges
import com.example.unifiedreader.feature.lists.toDraft
import java.io.IOException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppListMembershipActionsTest {
    private val issue = sampleItem("issue", format = FormatType.CBZ)
    private val orbit = sampleItem("orbit", format = FormatType.EPUB).copy(sourceType = SourceType.BOOKORBIT)
    private val failures = mutableListOf<String>()
    private val queued = mutableListOf<Pair<String, Boolean>>()
    private var flushes = 0
    private val releaseRemoval = CompletableDeferred<Unit>()
    private val mirror = object : ServerWantToRead {
        override val sourceType = SourceType.KAVITA
        override fun seriesIdOf(item: ReadableItem) = item.id.takeIf { item.sourceType == sourceType }
        override suspend fun add(seriesIds: Set<String>): Unit = error("Refused")
        override suspend fun remove(seriesIds: Set<String>) {
            releaseRemoval.await()
            throw IOException()
        }
    }
    private val queue = object : QueuedWantToRead {
        override fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long): Boolean {
            if (entry.itemId != orbit.id) return false
            queued += entry.itemId to wanted
            return true
        }

        override suspend fun flush() {
            flushes++
            error("Read only")
        }
    }

    @Test
    fun refusedMirrorsKeepLocalPicksAndOnlyKavitaReportsThroughTheAction() = runTest {
        withLists { lists, store ->
            val wanted = lists.lists.first { it.isNotEmpty() }.single()
            val books = listOf(issue, orbit)
            lists.setInList(wanted, books, inList = true) { failures += it }
            runCurrent()
            val saved = store.lists.first().single()
            assertEquals(books.map { it.id }, saved.entries.map { it.itemId })
            assertEquals(listOf("Kavita's Want to read didn't change: Refused"), failures)
            assertEquals(1, flushes)

            lists.setInList(saved, listOf(orbit), inList = false) { failures += it }
            runCurrent()
            assertEquals(listOf(issue.id), store.lists.first().single().entries.map { it.itemId })
            assertEquals(listOf(orbit.id to true, orbit.id to false), queued)
            assertEquals(2, flushes)
            assertEquals(1, failures.size)
        }
    }

    @Test
    fun immediateUndoWaitsForRefusedRemovalAndRestoresBothEntries() = runTest {
        withLists { lists, store ->
            store.addItems(UserListIds.WantToRead, listOf(issue, orbit))
            val wanted = lists.lists.first { it.singleOrNull()?.entries?.size == 2 }.single()
            val undo = lists.changeBooks(ListBookChange(wanted, lists.catalog.keys, remove = true)) { failures += it }
            undo()
            runCurrent()
            assertTrue(store.lists.first().single().entries.isEmpty())
            assertTrue(failures.isEmpty())

            releaseRemoval.complete(Unit)
            runCurrent()
            assertEquals(wanted.entries, store.lists.first().single().entries)
            assertEquals(listOf(orbit.id to true, orbit.id to false, orbit.id to true), queued)
            assertEquals(
                listOf(
                    "Kavita's Want to read didn't change: Kavita couldn't be reached",
                    "Kavita's Want to read didn't change: Refused",
                ),
                failures,
            )
        }
    }

    @Test
    fun deviceListChangesDoNotRequestEitherMirror() = runTest {
        withLists { lists, store ->
            releaseRemoval.complete(Unit)
            val id = store.createList("Mine")
            val mine = store.lists.first().single { it.id == id }
            lists.setInList(mine, listOf(issue, orbit), inList = true) { failures += it }
            runCurrent()
            assertEquals(listOf(issue.id, orbit.id), store.lists.first().single { it.id == id }.entries.map { it.itemId })
            lists.setInList(mine, listOf(issue), inList = false) { failures += it }
            runCurrent()
            assertEquals(listOf(orbit.id), store.lists.first().single { it.id == id }.entries.map { it.itemId })
            assertTrue(queued.isEmpty())
            assertTrue(failures.isEmpty())
        }
    }

    @Test
    fun unavailableServerDraftFailsImmediatelyWithoutFallingBackToDeviceStorage() = runTest {
        withLists { lists, store ->
            val id = store.createList("Mine", listOf(issue))
            val mine = store.lists.first().single { it.id == id }
            val draft = mine.toDraft().copy(
                kind = UserListKind.ServerReadingList, itemIds = emptyList(), removedItemIds = setOf(issue.id),
            )
            val saved = lists.applyDraft(draft, onServerSaved = { error("Unexpected save") }) { failures += it }
            assertNull(saved)
            assertEquals(listOf("This list is unavailable"), failures)
            runCurrent()
            assertEquals(mine, store.lists.first().single { it.id == id })
        }
    }

    private suspend fun TestScope.withLists(check: suspend (AppListsViewModel, RoomUserListStore) -> Unit) {
        val database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        val store = RoomUserListStore(
            database.userListDao(), Dispatchers.Unconfined, changes = WantToReadChanges(database, setOf(queue), backgroundScope),
        )
        store.lists.first()
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val lists = AppListsViewModel(
            store, ServerListStores(emptyList()), mirror, RoomListPreferencesStore(database.listPreferenceDao(), Dispatchers.Unconfined),
        )
        try {
            lists.catalog = listOf(issue, orbit).associateBy(ReadableItem::id)
            check(lists, store)
        } finally {
            releaseRemoval.complete(Unit)
            clearViewModel(lists)
            runCurrent()
            Dispatchers.resetMain()
            database.close()
        }
    }
}
