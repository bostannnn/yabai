package com.example.unifiedreader

import com.example.unifiedreader.core.model.LibraryTagChoice
import com.example.unifiedreader.core.model.LibraryTagField
import com.example.unifiedreader.core.model.LibraryTagKind
import com.example.unifiedreader.core.model.LibraryTagSortChange
import com.example.unifiedreader.core.model.LibraryTagSorting
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.tags.LibraryTagChoiceStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppLibraryTagsViewModelTest {
    @Test
    fun `the first Room emission cannot hide a pending choice and later updates still reach the screen`() = runTest {
        val source = SourceType.KAVITA
        val first = LibraryTagSortChange(LibraryTagField.TAG, "Rome", LibraryTagChoice(LibraryTagKind.ERA))
        val last = first.copy(name = " rome ", choice = LibraryTagChoice(LibraryTagKind.PLACE))
        val other = first.copy(name = "Paris")
        val release = CompletableDeferred<Unit>()
        val store = object : LibraryTagChoiceStore {
            override val sortings = MutableStateFlow(mapOf(source to LibraryTagSorting()))

            override suspend fun sort(source: SourceType, changes: List<LibraryTagSortChange>) {
                if (changes.single() == last) release.await()
            }
        }
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val viewModel = AppLibraryTagsViewModel(store)
        try {
            runCurrent()
            viewModel.sort(source, listOf(first))
            viewModel.sort(source, listOf(last))
            runCurrent()
            val intermediate = LibraryTagSorting().with(listOf(first, other))
            store.sortings.value = mapOf(source to intermediate)
            runCurrent()
            val confirmed = intermediate.with(listOf(last))
            assertEquals(confirmed, viewModel.sortings.value?.get(source))

            release.complete(Unit)
            runCurrent()
            assertEquals(confirmed, viewModel.sortings.value?.get(source))
            store.sortings.value = mapOf(source to confirmed)
            runCurrent()
            store.sortings.value = mapOf(source to intermediate)
            runCurrent()
            assertEquals(intermediate, viewModel.sortings.value?.get(source))
        } finally {
            clearViewModel(viewModel)
            Dispatchers.resetMain()
        }
    }

    @Test
    fun `a slow first tag write cannot replace the second choice`() = runTest {
        val source = SourceType.KAVITA
        val first = LibraryTagSortChange(LibraryTagField.TAG, "Rome", LibraryTagChoice(LibraryTagKind.ERA))
        val last = first.copy(choice = LibraryTagChoice(LibraryTagKind.PLACE))
        val release = CompletableDeferred<Unit>()
        val writes = mutableListOf<LibraryTagSortChange>()
        val store = object : LibraryTagChoiceStore {
            override val sortings = MutableStateFlow(mapOf(source to LibraryTagSorting()))

            override suspend fun sort(source: SourceType, changes: List<LibraryTagSortChange>) {
                if (changes.single() == first) release.await()
                writes += changes
                sortings.value = mapOf(source to sortings.value.getValue(source).with(changes))
            }
        }
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        val viewModel = AppLibraryTagsViewModel(store)
        try {
            runCurrent()
            viewModel.sort(source, listOf(first))
            runCurrent()
            viewModel.sort(source, listOf(last))
            runCurrent()
            assertEquals(last.choice.kind, viewModel.sortings.value?.get(source)?.kindOf("Rome"))
            release.complete(Unit)
            runCurrent()

            assertEquals(listOf(first, last), writes)
            assertEquals(last.choice.kind, store.sortings.value.getValue(source).kindOf("Rome"))
            assertEquals(last.choice.kind, viewModel.sortings.value?.get(source)?.kindOf("Rome"))
        } finally {
            clearViewModel(viewModel)
            Dispatchers.resetMain()
        }
    }
}
