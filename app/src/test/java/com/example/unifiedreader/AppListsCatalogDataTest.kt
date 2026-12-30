package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.feature.lists.ListCacheOwner
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableSharedFlow
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

class AppListsCatalogDataTest {
    private val book = sampleItem(id = "book-1", title = "Left Behind", format = FormatType.EPUB)
    private val ownList = UserList(
        id = "list-1",
        name = "Mine",
        description = null,
        kind = UserListKind.User,
        order = UserListOrder.Custom,
        hideFinished = false,
        createdAtEpochMillis = 1L,
        updatedAtEpochMillis = 1L,
        lastOpenedAtEpochMillis = 0L,
        entries = emptyList(),
    )
    private val inputs = ListsCatalogInputs(
        snapshot = ListSnapshot(listOf("first"), listOf(ownList), emptyList()),
        items = listOf(book),
        // Read a year ago and left part way: Stalled holds it.
        progress = mapOf(
            book.id to ItemProgressSummary(
                label = "Continue",
                fraction = 0.4f,
                lastReadAtEpochMillis = System.currentTimeMillis() - 365L * 24 * 60 * 60 * 1000,
            ),
        ),
        onDevice = emptySet(),
        connected = setOf(SourceType.KAVITA),
    )

    @Test
    fun `the displayed catalog waits for the server snapshot even if it is empty`() {
        val local = ListsCatalogInputs(
            ListSnapshot(inputs.owners, inputs.stored), inputs.items, inputs.progress, inputs.onDevice, inputs.connected,
        ).catalogData()
        assertFalse(local.completeFor(inputs.connected))
        assertTrue(inputs.catalogData().completeFor(inputs.connected))
        assertFalse(inputs.catalogData().completeFor(setOf(SourceType.GRIMMORY)))
    }

    @OptIn(ExperimentalCoroutinesApi::class)
    @Test
    fun retainedCatalogIsUnavailableDuringAndAfterAnOwnerSwitch() = runTest {
        val owner = object : ListCacheOwner {
            override var activeOwner = "first"
            override val cacheOwners = MutableStateFlow<String?>(activeOwner)
        }
        val rows = MutableSharedFlow<List<UserList>>()
        var invalidated = false
        val snapshots = AppListSnapshots(listOf(owner), rows, flowOf(emptyList()), backgroundScope) { invalidated = true }
        runCurrent()
        rows.emit(inputs.stored)
        runCurrent()
        val previous = snapshots.state.value
        assertEquals(inputs.stored, previous.lists)
        val retained = inputs.catalogData()
        snapshots.retained = retained
        assertSame(retained, snapshots.retained)

        owner.activeOwner = "second"
        assertEquals(null, snapshots.retained)
        assertTrue(snapshots.current(previous).lists.isEmpty())
        owner.cacheOwners.value = null
        runCurrent()
        assertTrue(invalidated)
        assertTrue(snapshots.lists.value.isEmpty())
        owner.cacheOwners.value = owner.activeOwner
        runCurrent()
        assertEquals(null, snapshots.retained)
        assertTrue(snapshots.current(previous).lists.isEmpty())
    }

    @Test
    fun `catalog data holds what the Lists screen used to work out as it opened`() {
        val data = inputs.catalogData()

        assertSame(book, data.itemsById.getValue(book.id))
        assertEquals(listOf(ownList.id), data.stored.map(UserList::id))
        assertEquals(UserListKind.Stalled, data.stalled.kind)
        assertEquals(listOf(book.id), data.stalled.entries.map { entry -> entry.itemId })
        assertTrue(data.shelves.isEmpty())
    }

    @Test
    fun `a finished comic series is a book of Finished, and is found by its id`() {
        val issues = listOf("1", "2").map { number ->
            book.copy(
                id = "kavita:item:$number", sourceType = SourceType.KAVITA, libraryId = "kavita:1", title = "Saga $number",
                format = FormatType.CBZ, kind = ReadableItemKind.COMIC, remoteFileType = "7",
            )
        }
        val read = ItemProgressSummary(label = "Finished", fraction = 1f, isFinished = true, lastReadAtEpochMillis = 1L)
        val data = ListsCatalogInputs(
            snapshot = ListSnapshot(emptyList(), emptyList(), emptyList()),
            items = issues + book,
            progress = issues.associate { issue -> issue.id to read },
            onDevice = emptySet(),
            connected = emptySet(),
        ).catalogData()

        val entry = data.finished.list.entries.single()
        assertEquals(2, data.itemsById.getValue(entry.itemId).issueCount)
    }

    @Test
    fun `kept catalog data is reused for the same lists and catalog, and worked out again for a new catalog`() {
        val data = inputs.catalogData()
        val sameInputs = ListsCatalogInputs(
            snapshot = ListSnapshot(inputs.owners, inputs.stored, inputs.storedShelves),
            items = inputs.items,
            progress = inputs.progress,
            onDevice = inputs.onDevice,
            // A new set with the same servers, as each screen update builds.
            connected = setOf(SourceType.KAVITA),
        )
        val refreshedCatalog = ListsCatalogInputs(
            snapshot = ListSnapshot(inputs.owners, inputs.stored, inputs.storedShelves),
            // The same books after a sync: a new list, so its books may have changed.
            items = listOf(book),
            progress = inputs.progress,
            onDevice = inputs.onDevice,
            connected = inputs.connected,
        )

        assertTrue(data.isFor(sameInputs))
        assertFalse(data.isFor(refreshedCatalog))
    }
}
