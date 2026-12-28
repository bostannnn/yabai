package com.example.unifiedreader

import androidx.room.Room
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.core.database.UnifiedReaderDatabase
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.ListLibraryMode
import com.example.unifiedreader.feature.lists.RoomListPreferencesStore
import com.example.unifiedreader.feature.lists.RoomUserListStore
import com.example.unifiedreader.feature.lists.ServerListStores
import com.example.unifiedreader.feature.lists.ServerWantToRead
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListIds
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.toUserListEntry
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppWantToReadSelectionTest {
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
