package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.database.entity.UserListEntryEntity
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.QueuedWantToRead
import com.example.unifiedreader.feature.lists.RoomListPreferencesStore
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.ServerWantToRead
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.lists.WantToReadChanges
import com.example.unifiedreader.feature.lists.toDraft
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppWantToReadSelectionTest {
    @Test
    fun mixedEditorRemovalDeliversKavitaWhileOrbitIsBlocked() = runTest {
        val database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        val orbit = ReadableItem(id = "o", sourceType = SourceType.BOOKORBIT, libraryId = "o", title = "O", format = FormatType.EPUB)
        val kavita = ReadableItem(id = "k", sourceType = SourceType.KAVITA, libraryId = "k", title = "K", format = FormatType.CBZ)
        val entered = CompletableDeferred<Unit>()
        val release = CompletableDeferred<Unit>()
        var flushes = 0
        val queued = object : QueuedWantToRead {
            override fun enqueue(entry: UserListEntryEntity, wanted: Boolean, at: Long) = entry.itemId == orbit.id && !wanted
            override suspend fun flush() {
                flushes++
                entered.complete(Unit)
                release.await()
            }
        }
        val removed = mutableListOf<Set<String>>()
        val mirror = object : ServerWantToRead {
            override val sourceType = SourceType.KAVITA
            override fun seriesIdOf(item: ReadableItem) = item.id.takeIf { item.sourceType == sourceType }
            override suspend fun add(seriesIds: Set<String>) = Unit
            override suspend fun remove(seriesIds: Set<String>) { removed += seriesIds }
        }
        val store = RoomUserListStore(database.userListDao(), Dispatchers.Unconfined,
            changes = WantToReadChanges(database, setOf(queued), backgroundScope))
        store.lists.first()
        store.addItems(UserListIds.WantToRead, listOf(orbit, kavita))
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val lists = AppListsViewModel(
            store, ServerListStores(emptyList()), mirror, RoomListPreferencesStore(database.listPreferenceDao(), Dispatchers.Unconfined),
        )
        try {
            lists.catalog = listOf(orbit, kavita).associateBy { it.id }
            val list = lists.lists.first { it.isNotEmpty() }.single()
            val job = lists.applyDraft(list.toDraft().copy(itemIds = emptyList(), removedItemIds = lists.catalog.keys))
            runCurrent()
            assertTrue(entered.isCompleted)
            assertTrue(checkNotNull(job).isCompleted)
            assertEquals(listOf(setOf(kavita.id)), removed)
            assertTrue(database.userListDao().getEntries(list.id).isEmpty())
            repeat(2) {
                store.addItems(list.id, listOf(orbit))
                store.removeItems(list.id, listOf(orbit.id))
            }
            runCurrent()
            assertEquals(1, flushes)
            release.complete(Unit)
            runCurrent()
            assertEquals(2, flushes)
        } finally {
            release.complete(Unit)
            clearViewModel(lists)
            runCurrent()
            Dispatchers.resetMain()
            database.close()
        }
    }

    @Test
    fun `replacing an issue keeps its series and removes only the abandoned series`() = runTest {
        val first = sampleItem("a1", format = FormatType.CBZ)
        val next = sampleItem("a2", format = FormatType.CBZ)
        val other = sampleItem("b1", format = FormatType.CBZ)
        val items = listOf(first, next, other)
        val list = UserList(
            UserListIds.WantToRead, "Want to read", null, UserListKind.WantToRead, UserListOrder.DateAdded, false, 1, 1, 0,
            listOf(first.toUserListEntry(0, 1), other.toUserListEntry(1, 1)),
        )
        val added = mutableListOf<Set<String>>()
        val removed = mutableListOf<Set<String>>()
        val mirror = object : ServerWantToRead {
            override val sourceType = SourceType.KAVITA
            override fun seriesIdOf(item: ReadableItem) = item.id.take(1)
            override suspend fun add(seriesIds: Set<String>) {
                added += seriesIds
            }
            override suspend fun remove(seriesIds: Set<String>) {
                removed += seriesIds
            }
        }
        val database = Room.inMemoryDatabaseBuilder(
            ApplicationProvider.getApplicationContext(), UnifiedReaderDatabase::class.java,
        ).allowMainThreadQueries().build()
        val store = RoomUserListStore(database.userListDao(), Dispatchers.Unconfined)
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val lists = AppListsViewModel(
            store, ServerListStores(emptyList()), mirror, RoomListPreferencesStore(database.listPreferenceDao(), Dispatchers.Unconfined),
        )
        val viewModel = createViewModel(sampleItems = items)
        try {
            runCurrent()
            store.addItems(list.id, listOf(first, other))
            lists.catalog = items.associateBy(ReadableItem::id)
            lists.routeState.openListSnapshot = list
            val mode = ListLibraryMode.AddBooks(list.id, list.name, SourceType.KAVITA, setOf(first.id, other.id))
            items.forEach(mode.selection::toggle)
            lists.routeState.libraryMode = mode

            finishAddingBooks(true, lists.routeState, viewModel, lists) { error(it) }
            runCurrent()

            assertEquals(listOf(setOf("b")), removed)
            assertEquals(listOf(next.id), database.userListDao().getEntries(list.id).map { it.itemId })

            val replaced = list.copy(entries = listOf(next.toUserListEntry(0, 1)))
            lists.setInList(replaced, listOf(next), inList = false)
            runCurrent()

            assertEquals(listOf(setOf("b"), setOf("a")), removed)
            assertEquals(emptyList<Set<String>>(), added)
        } finally {
            clearViewModel(viewModel)
            clearViewModel(lists)
            runCurrent()
            Dispatchers.resetMain()
            database.close()
        }
    }
}
