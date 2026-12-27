package com.example.unifiedreader

import com.example.unifiedreader.core.model.FormatType
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@OptIn(ExperimentalCoroutinesApi::class)
@RunWith(RobolectricTestRunner::class)
class AppReaderCoordinatorTest {
    private val first = sampleItem(id = "first", format = FormatType.CBZ)
    private val next = sampleItem(id = "next", format = FormatType.CBZ)
    private val order = AppReaderListContext("list", "Reading", listOf(first.id, next.id))

    @Test
    fun `back before read next resolves leaves the reader closed`() = withReader { viewModel ->
        viewModel.onReaderNextRequested()
        viewModel.onBackPressed()
        runCurrent()

        assertNull(viewModel.uiState.activeReader)
        assertNull(viewModel.uiState.selectedItemId)
    }

    @Test
    fun `back before completion resolves leaves finished closed`() = withReader { viewModel ->
        viewModel.onReaderCompletionRequested()
        viewModel.onBackPressed()
        runCurrent()

        assertNull(viewModel.uiState.readerCompletionState)
    }

    @Test
    fun `reopening the same book cannot receive its old completion`() = withReader { viewModel ->
        viewModel.onReaderCompletionRequested()
        viewModel.onBackPressed()
        viewModel.onListItemSelected(first, order)
        runCurrent()

        assertEquals(first.id, viewModel.uiState.selectedItemId)
        assertNull(viewModel.uiState.readerCompletionState)
    }

    @Test
    fun `dismissing finished cancels its pending next book`() = withReader { viewModel ->
        viewModel.onReaderCompletionRequested()
        runCurrent()
        assertEquals(next.id, viewModel.uiState.readerCompletionState?.nextItemId)

        viewModel.startReaderCompletionNextItem()
        viewModel.dismissReaderCompletion()
        runCurrent()

        assertEquals(first.id, viewModel.uiState.selectedItemId)
        assertNull(viewModel.uiState.readerCompletionState)
    }

    // Hold the lookup on Main until the navigation event has run.
    private fun withReader(scenario: TestScope.(AppViewModel) -> Unit) = runTest {
        Dispatchers.setMain(StandardTestDispatcher(testScheduler))
        var viewModel: AppViewModel? = null
        try {
            viewModel = createViewModel(sampleItems = listOf(first, next))
            runCurrent()
            viewModel.onListItemSelected(first, order)
            assertEquals(first, viewModel.uiState.selectedItem)
            scenario(viewModel)
        } finally {
            viewModel?.let(::clearViewModel)
            runCurrent()
            Dispatchers.resetMain()
        }
    }
}
