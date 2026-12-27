package com.example.unifiedreader

import android.app.Application
import android.graphics.Bitmap
import android.net.Uri
import androidx.activity.ComponentActivity
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.test.hasScrollToNodeAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.test.core.app.ApplicationProvider
import androidx.test.ext.junit.runners.AndroidJUnit4
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadResult
import com.example.unifiedreader.feature.reader.comics.ComicPageLoadPriority
import com.example.unifiedreader.feature.reader.comics.ComicSpreadMode
import com.example.unifiedreader.feature.reader.comics.ComicsSpreadModeKey
import com.example.unifiedreader.feature.reader.comics.ComicPageSource
import com.example.unifiedreader.feature.reader.comics.ComicPageSpec
import com.example.unifiedreader.feature.reader.comics.ComicsReaderSessionAdapter
import com.example.unifiedreader.feature.reader.comics.comicsReaderFactory
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import org.junit.After
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class UnifiedReaderAppFlowTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<ComponentActivity>()

    /** Stands in for the app scope; cancelled after each test. */
    private val flowTestScope = CoroutineScope(SupervisorJob() + Dispatchers.Default)

    @After
    fun cancelFlowTestScope() {
        flowTestScope.cancel()
    }

    private val comic = ReadableItem(
        id = "imported-akira", sourceType = SourceType.LOCAL, libraryId = "local-imports", isLocalImport = true,
        title = "Imported Akira", format = FormatType.CBZ, description = "Imported local CBZ with 3 pages.", coverUrl = null,
    )

    /** An app without a source, with a picker that hands over [comic]. */
    private fun launch() {
        val sessions = FakeReaderSessionStore(
            initialSessions = mapOf(
                comic.id to ReaderSessionSnapshot(
                    itemId = comic.id, preferences = mapOf(ComicsSpreadModeKey to ComicSpreadMode.Single.name),
                ),
            ),
        )
        val directions = FakeComicReadingDirectionPreferencesStore()
        val modes = FakeComicReaderModePreferencesStore()
        val adapter = ComicsReaderSessionAdapter(sessions, directions, modes, scope = flowTestScope)
        val pages = FlowTestComicPageSource(pageCount = 3)
        val uri = Uri.parse("content://imports/akira.cbz")
        val viewModel = createViewModel(
            importedRepository = importedLocalDocumentRepository(comic, uri, pageCount = 3),
            pageSource = pages,
            progressStore = adapter,
            preferencesStore = adapter,
            comicReadingDirectionPreferencesStore = directions,
            comicReaderModePreferencesStore = modes,
            readerSessionStore = sessions,
            readerFactories = listOf(
                comicsReaderFactory(pageSource = pages, progressStore = adapter, preferencesStore = adapter),
            ),
        )
        composeRule.setContent {
            UnifiedReaderAppContent(
                viewModel = viewModel,
                onImportLocalFileClick = {
                    importDocumentIntoApp(ApplicationProvider.getApplicationContext<Application>().contentResolver, viewModel, uri)
                },
            )
        }
    }

    private fun import() {
        // The very first launch asks where the books are; a device that has seen it opens on the library.
        val start = "Files on this device"
        val more = "More options"
        composeRule.waitUntil(5_000) {
            composeRule.onAllNodesWithText(start).fetchSemanticsNodes().isNotEmpty() ||
                composeRule.onAllNodesWithContentDescription(more).fetchSemanticsNodes().isNotEmpty()
        }
        if (composeRule.onAllNodesWithText(start).fetchSemanticsNodes().isNotEmpty()) {
            composeRule.onNodeWithText(start).performClick()
        } else {
            composeRule.onNodeWithContentDescription(more).performClick()
            composeRule.waitForText("Import a file")
            composeRule.onNodeWithText("Import a file").performClick()
        }
        composeRule.waitForText("1 / 3")
    }

    private fun backToTheLibrary() {
        composeRule.onNodeWithContentDescription("Back to library").performClick()
        composeRule.waitUntil(5_000) { composeRule.onAllNodes(gridCard).fetchSemanticsNodes().isNotEmpty() }
    }

    @Test
    fun anImportedComicOpensAndComesBackAtTheLastPage() {
        launch()
        import()
        composeRule.onNodeWithTag(comicGestureSurfaceTag("spread-0-full")).performTouchInput { swipeLeft() }
        composeRule.waitForText("2 / 3")
        backToTheLibrary()
        composeRule.onNode(gridCard).performClick()
        composeRule.waitForText("2 / 3")
    }

    @Test
    fun anImportedComicCanBeRemoved() {
        launch()
        import()
        backToTheLibrary()
        composeRule.onNodeWithContentDescription("More actions").performClick()
        composeRule.waitForText("Local file")
        // The last row of the book's page.
        composeRule.onAllNodes(hasScrollToNodeAction()).onLast().performScrollToNode(hasText("Remove from library"))
        composeRule.onNodeWithText("Remove from library").performClick()
        composeRule.waitForText("Remove from library?")
        composeRule.onNodeWithText("Remove").performClick()
        composeRule.waitUntil(5_000) { composeRule.onAllNodes(gridCard).fetchSemanticsNodes().isEmpty() }
    }
}

private fun importedLocalDocumentRepository(
    importedItem: ReadableItem,
    importUri: Uri,
    pageCount: Int,
): FakeLocalDocumentRepository = FakeLocalDocumentRepository(
    importResult = importedItem,
    pageCounts = mutableMapOf(importedItem.id to pageCount),
    expectedImportUri = importUri,
)

private fun androidx.compose.ui.test.junit4.AndroidComposeTestRule<*, *>.waitForText(
    text: String,
    timeoutMillis: Long = 5_000,
) {
    waitUntil(timeoutMillis = timeoutMillis) {
        onAllNodesWithText(text).fetchSemanticsNodes().isNotEmpty()
    }
}

private fun comicGestureSurfaceTag(
    spreadId: String,
): String = "comic-gesture-surface-$spreadId"

private class FlowTestComicPageSource(
    private val pageCount: Int,
) : ComicPageSource {
    private val imagesById = List(pageCount) { index ->
        "page-$index" to Bitmap.createBitmap(32, 48, Bitmap.Config.ARGB_8888).apply {
            eraseColor(
                when (index) {
                    0 -> android.graphics.Color.RED
                    1 -> android.graphics.Color.GREEN
                    else -> android.graphics.Color.BLUE
                },
            )
        }.asImageBitmap()
    }.toMap()

    override fun getPages(item: ReadableItem): List<ComicPageSpec> = List(pageCount) { index ->
        ComicPageSpec(
            id = "page-$index",
            pageIndex = index,
            contentDescription = "${item.title} page ${index + 1}",
        )
    }

    override suspend fun loadPageImage(
        item: ReadableItem,
        page: ComicPageSpec,
        priority: ComicPageLoadPriority,
    ): ComicPageLoadResult = ComicPageLoadResult.Success(
        image = imagesById.getValue(page.id),
    )
}
