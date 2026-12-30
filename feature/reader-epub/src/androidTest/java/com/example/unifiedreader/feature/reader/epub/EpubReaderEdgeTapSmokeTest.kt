package com.example.unifiedreader.feature.reader.epub

import android.content.res.Configuration
import android.net.Uri
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.swipeDown
import androidx.compose.ui.test.click
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onAllNodesWithTag
import androidx.compose.ui.test.onAllNodesWithContentDescription
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.onLast
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.test.swipeLeft
import androidx.compose.ui.test.swipeUp
import androidx.fragment.app.FragmentActivity
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.feature.reader.core.ReaderLocator
import com.example.unifiedreader.feature.reader.core.ReaderProgressSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionSnapshot
import com.example.unifiedreader.feature.reader.core.ReaderSessionStore
import com.example.unifiedreader.feature.reader.core.curl.PageTurnStyle
import com.example.unifiedreader.feature.reader.preferences.InMemoryReaderPageColorPreferencesStore
import com.example.unifiedreader.feature.reader.preferences.ReaderDisplayPreferences
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.theme.ReaderPageColor
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.runBlocking
import org.junit.Rule
import org.junit.Test
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class EpubReaderEdgeTapSmokeTest {
    @get:Rule
    val composeRule = createAndroidComposeRule<FragmentActivity>()

    @Test
    fun scrollUsesTheWholeViewportAndKeepsChapterProgressWhenLabelsAreHidden() {
        val item = sampleEpubItem(id = "epub-continuous")
        val settings = ReaderDisplayPreferences()
        val session = ReaderSessionSnapshot(
            itemId = item.id,
            preferences = mapOf(
                EpubLayoutModeKey to EpubReaderLayoutMode.Scroll.name,
                EpubLayoutOverrideKey to "true",
            ),
        )
        val store = FakeReaderSessionStore(mapOf(item.id to session))
        val document = sampleEpubUri(item)
        composeRule.setContent {
            EpubReaderScreen(
                item = item,
                sessionStore = store,
                documentUri = document,
                displayPreferences = settings,
                onBack = {},
            )
        }
        waitForReaderReady(expectControls = false)
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertDoesNotExist()
        tapViewportAtCenter()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithText("Opening", substring = true).fetchSemanticsNodes().isNotEmpty()
        }
        hideOverlay()
        val viewport = composeRule.onNodeWithTag(EpubReaderViewportTag)
        val height = viewport.fetchSemanticsNode().size.height
        fun verifyFrame() {
            composeRule.runOnUiThread {
                val reader = composeRule.activity.supportFragmentManager.fragments
                    .filterIsInstance<EpubNavigatorFragment>().single()
                assertEquals(height, reader.requireView().height)
            }
            composeRule.onNodeWithTag(EpubPageHeadsTag).assertDoesNotExist()
            composeRule.onNodeWithTag(EpubPageNumbersTag).assertDoesNotExist()
        }
        verifyFrame()
        settings.pageNumbers.setVisible(false)
        verifyFrame()
        settings.pageNumbers.setVisible(true)
        verifyFrame()

        tapViewportAtCenter()
        composeRule.onNodeWithContentDescription("Table of contents").assertExists()
        // Each chapter is short enough that a single web view would stop at its bottom.
        repeat(3) { viewport.performTouchInput { swipeUp(durationMillis = 650) } }
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertDoesNotExist()
        tapViewportAtCenter()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            listOf("Edges", "Typography", "Next").any { chapter ->
                composeRule.onAllNodesWithText(chapter, substring = true).fetchSemanticsNodes().isNotEmpty()
            }
        }
        composeRule.onNodeWithContentDescription("Table of contents").assertExists()
        composeRule.onNodeWithContentDescription("Reader preferences").assertExists()
        val progress = composeRule.onNodeWithContentDescription("Reading position")
            .fetchSemanticsNode().config[SemanticsProperties.StateDescription]
        assertTrue(progress.endsWith("%") && progress.removeSuffix("%").toInt() in 1..100)
        repeat(4) { viewport.performTouchInput { swipeDown(durationMillis = 650) } }
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertDoesNotExist()
        tapViewportAtCenter()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithText("Opening", substring = true).fetchSemanticsNodes().isNotEmpty()
        }
        hideOverlay()
        verifyFrame()
    }

    @Test
    fun heldCurlAppearsAndCancelledTurnRestoresLiveReadiumLocation() {
        val item = sampleEpubItem(id = "epub-curl-cancel")
        val sessionStore = FakeReaderSessionStore(mapOf(
            item.id to ReaderSessionSnapshot(itemId = item.id, preferences = mapOf(
                EpubPageTurnStyleKey to PageTurnStyle.Curl.name,
                EpubLayoutModeKey to EpubReaderLayoutMode.SinglePage.name,
                EpubLayoutOverrideKey to "true",
            )),
        ))
        val documentUri = sampleEpubUri(item)
        composeRule.setContent {
            EpubReaderScreen(item = item, sessionStore = sessionStore, documentUri = documentUri, onBack = {})
        }
        waitForReaderReady()
        hideOverlay()
        val navigator = composeRule.activity.supportFragmentManager.fragments.filterIsInstance<EpubNavigatorFragment>().single()
        val original = navigator.currentLocator.value
        val viewport = composeRule.onNodeWithTag(EpubReaderViewportTag)
        viewport.performTouchInput {
            down(Offset(width * 0.9f, height * 0.5f))
            moveTo(Offset(width * 0.35f, height * 0.5f), delayMillis = 100)
        }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubPageCurlSurfaceTag).fetchSemanticsNodes().isNotEmpty()
        }
        viewport.performTouchInput {
            moveTo(Offset(width * 0.9f, height * 0.5f), delayMillis = 100)
            up()
        }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubPageCurlSurfaceTag).fetchSemanticsNodes().isEmpty()
        }
        assertEquals(original.href, navigator.currentLocator.value.href)
        assertEquals(original.locations.progression, navigator.currentLocator.value.locations.progression)
        viewport.performTouchInput { swipeLeft(durationMillis = 80) }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            navigator.currentLocator.value != original &&
                composeRule.onAllNodesWithTag(EpubPageCurlSurfaceTag).fetchSemanticsNodes().isEmpty()
        }
    }

    @Test
    fun topCenterTapOnLiveEpubSurfaceShowsOverlay() {
        val sessionStore = FakeReaderSessionStore()
        val item = sampleEpubItem()
        val documentUri = sampleEpubUri(item)

        composeRule.setContent {
            EpubReaderScreen(
                item = item,
                sessionStore = sessionStore,
                documentUri = documentUri,
                onBack = {},
            )
        }

        waitForReaderReady()
        hideOverlay()

        tapViewportAtTopEdge()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderOverlayTag).fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertExists()
    }

    @Test
    fun bottomCenterTapOnLiveEpubSurfaceShowsOverlay() {
        val sessionStore = FakeReaderSessionStore()
        val item = sampleEpubItem(id = "epub-edge-bottom")
        val documentUri = sampleEpubUri(item)

        composeRule.setContent {
            LightThemeTestSurface {
                EpubReaderScreen(
                    item = item,
                    sessionStore = sessionStore,
                    documentUri = documentUri,
                    onBack = {},
                )
            }
        }

        waitForReaderReady()
        hideOverlay()

        tapViewportAtBottomEdge()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderOverlayTag).fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertExists()
    }

    @Test
    fun pickingAPageColourKeepsItForTheBookAndForBooksNotSet() {
        val item = sampleEpubItem(id = "epub-page-colour")
        val documentUri = sampleEpubUri(item)
        val sessionStore = FakeReaderSessionStore()
        val pageColor = InMemoryReaderPageColorPreferencesStore()

        composeRule.setContent {
            LightThemeTestSurface {
                EpubReaderScreen(
                    item = item,
                    sessionStore = sessionStore,
                    documentUri = documentUri,
                    displayPreferences = ReaderDisplayPreferences(pageColor = pageColor),
                    onBack = {},
                )
            }
        }

        waitForReaderReady()
        composeRule.onNodeWithContentDescription("Reader preferences").performClick()
        val pageTab = composeRule.onAllNodes(hasText("Page") and hasClickAction())
        if (pageTab.fetchSemanticsNodes().isNotEmpty()) pageTab.onFirst().performClick()
        composeRule.onNodeWithText(ReaderPageColor.Sepia.label).performScrollTo().performClick()

        composeRule.waitUntil(timeoutMillis = 10_000) {
            val preferences = sessionStore.sessionByItemIdFlow.value[item.id]?.preferences.orEmpty()
            preferences[EpubThemeOverrideKey] == "true" &&
                preferences[EpubThemeKey] == ReaderPageColor.Sepia.name &&
                pageColor.pickFlow.value.name == ReaderPageColor.Sepia.name
        }
    }

    @Test
    fun customTypographySurvivesPublisherModeAndSavesTheNewSteps() {
        val item = sampleEpubItem("epub-type")
        val document = sampleEpubUri(item)
        val store = FakeReaderSessionStore()
        composeRule.setContent {
            LightThemeTestSurface {
                EpubReaderScreen(item = item, sessionStore = store, documentUri = document, onBack = {})
            }
        }
        waitForReaderReady()
        composeRule.onNodeWithContentDescription("Reader preferences").performClick()
        composeRule.onNodeWithText("Font").performScrollTo().performClick()
        composeRule.onNodeWithText("Sans").performScrollTo().performClick()
        composeRule.onNodeWithContentDescription("Increase Text size").performScrollTo().performClick()
        composeRule.onNodeWithContentDescription("Decrease Line height").performScrollTo().performClick()
        composeRule.onNodeWithText("Book's own").performScrollTo().performClick()
        composeRule.onNodeWithContentDescription("Line height").assertDoesNotExist()
        composeRule.onNodeWithText("Custom").performClick()
        composeRule.onNodeWithText("Sans").assertExists()
        composeRule.onNodeWithText("105%").assertExists()
        composeRule.onNodeWithText("Spacing").performClick()
        composeRule.onNodeWithText("Wide").performScrollTo().performClick()
        composeRule.onNodeWithText("2").performScrollTo().performClick()
        composeRule.onNodeWithContentDescription("Close").performClick()
        composeRule.waitUntil(timeoutMillis = 5_000) {
            val preferences = store.sessionByItemIdFlow.value[item.id]?.preferences.orEmpty()
            preferences[EpubFontSizeKey] == "1.05" && preferences[EpubLineHeightKey] == "1.4" &&
                preferences[EpubFontFamilyKey] == "Sans" && preferences[EpubParagraphIndentKey] == "2.0" &&
                preferences[EpubPageMarginsKey] == "2.0"
        }
    }

    @Test
    fun autoLayoutClearsPersistedLayoutOverride() {
        val item = sampleEpubItem(id = "epub-layout-reset")
        val documentUri = sampleEpubUri(item)
        val sessionStore = FakeReaderSessionStore(
            initialSessions = mapOf(
                item.id to ReaderSessionSnapshot(
                    itemId = item.id,
                    preferences = mapOf(
                        EpubLayoutModeKey to EpubReaderLayoutMode.DoublePage.name,
                        EpubLayoutOverrideKey to true.toString(),
                    ),
                ),
            ),
        )

        composeRule.setContent {
            LightThemeTestSurface {
                EpubReaderScreen(
                    item = item,
                    sessionStore = sessionStore,
                    documentUri = documentUri,
                    onBack = {},
                )
            }
        }

        waitForReaderReady()
        openLayoutMenu()
        composeRule.onAllNodesWithText("Auto").onLast().performClick()

        val expectedDefaultLayoutMode = expectedDefaultLayoutMode()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            val preferences = sessionStore.sessionByItemIdFlow.value[item.id]?.preferences.orEmpty()
            preferences[EpubLayoutOverrideKey] == "false" &&
                preferences[EpubLayoutModeKey] == expectedDefaultLayoutMode.name
        }
    }

    @Test
    fun tableOfContentsButtonShowsBottomSheet() {
        val sessionStore = FakeReaderSessionStore()
        val item = sampleEpubItem(id = "epub-toc-sheet")
        val documentUri = sampleEpubUri(item)

        composeRule.setContent {
            LightThemeTestSurface {
                EpubReaderScreen(
                    item = item,
                    sessionStore = sessionStore,
                    documentUri = documentUri,
                    onBack = {},
                )
            }
        }

        waitForReaderReady()
        composeRule.onNodeWithContentDescription("Table of contents").performClick()
        composeRule.onNodeWithTag(EpubTocSheetTag).assertExists()
        composeRule.onNodeWithText("Contents").assertExists()
    }

    @Test
    fun contentsAndSettingsShareAdaptiveEdgesAndDismissWithoutMovingTheBook() {
        val item = sampleEpubItem(id = "epub-sheet-placement")
        val store = FakeReaderSessionStore()
        val annotations = EpubHighlightsReviewStore()
        val settings = ReaderDisplayPreferences()
        val document = sampleEpubUri(item)
        composeRule.setContent {
            LightThemeTestSurface {
                val highlights = rememberEpubHighlights(annotations, item, settings.pageColor)
                CompositionLocalProvider(LocalEpubHighlights provides highlights) {
                    EpubReaderScreen(item = item, sessionStore = store, documentUri = document, displayPreferences = settings, onBack = {})
                }
            }
        }
        waitForReaderReady()
        val compact = AppWindowWidth.of(composeRule.activity.resources.configuration.screenWidthDp) ==
            AppWindowWidth.Compact
        val viewport = composeRule.onNodeWithTag(EpubReaderViewportTag)
        val frame = viewport.fetchSemanticsNode().boundsInWindow
        // A non-edge-to-edge test activity insets the book above the system navigation bar.
        // The modal has its own edge-to-edge window and must cover that inset too.
        val windowBottom = composeRule.runOnIdle { composeRule.activity.window.decorView.height.toFloat() }
        val slider = composeRule.onNodeWithContentDescription("Reading position")
        val initial = slider.fetchSemanticsNode().config[SemanticsProperties.StateDescription]
        fun checkPanel(action: String, tag: String) {
            composeRule.onNodeWithContentDescription(action).performClick()
            val panel = composeRule.onNodeWithTag(tag)
            composeRule.waitForIdle()
            val bounds = panel.assertIsDisplayed().fetchSemanticsNode().boundsInWindow
            if (tag == EpubPreferencesSheetTag) {
                slider.assertDoesNotExist()
                composeRule.onNodeWithContentDescription("Reader preferences").assertDoesNotExist()
                val tab = composeRule.onAllNodes(hasText("Page") and hasClickAction()).onFirst()
                val tabTop = tab.assertIsDisplayed().fetchSemanticsNode().boundsInWindow.top
                listOf("Spacing", "Layout", "Page").forEach { label ->
                    composeRule.onAllNodes(hasText(label) and hasClickAction()).onFirst().performClick()
                    composeRule.waitForIdle()
                    assertEquals("$label must keep tabs pinned", tabTop, tab.fetchSemanticsNode().boundsInWindow.top, 1f)
                }
                composeRule.onNodeWithContentDescription("Page colour").assertIsDisplayed()
            } else if (tag == "epub-highlights") {
                composeRule.onNodeWithText("Select text to highlight it.").assertIsDisplayed()
            } else {
                composeRule.onNodeWithText("Opening").assertIsDisplayed()
            }
            val handle = composeRule.onNodeWithTag("app-sheet-grabber", useUnmergedTree = true)
            if (compact) {
                handle.assertIsDisplayed()
                assertEquals("$tag left edge", frame.left, bounds.left, 1f)
                assertEquals("$tag width", frame.width, bounds.width, 1f)
                assertEquals("$tag bottom edge", windowBottom, bounds.bottom, 1f)
            } else {
                handle.assertDoesNotExist()
                composeRule.onNodeWithTag("app-sheet-scrim", useUnmergedTree = true).assertIsDisplayed()
                assertTrue("$tag should leave part of the book visible", bounds.width < frame.width)
                val rtl = composeRule.activity.resources.configuration.layoutDirection == android.view.View.LAYOUT_DIRECTION_RTL
                assertEquals("$tag side", (tag != EpubPreferencesSheetTag) != rtl, bounds.center.x < frame.center.x)
            }
            composeRule.onNodeWithContentDescription("Close").performClick()
            composeRule.waitUntil(timeoutMillis = 5_000) {
                composeRule.onAllNodesWithTag(tag).fetchSemanticsNodes().isEmpty()
            }
            composeRule.onNodeWithTag("app-sheet-scrim", useUnmergedTree = true).assertDoesNotExist()
            assertEquals(frame, viewport.fetchSemanticsNode().boundsInWindow)
            assertEquals(initial, slider.fetchSemanticsNode().config[SemanticsProperties.StateDescription])
        }
        checkPanel("Table of contents", EpubTocSheetTag)
        checkPanel("Highlights", "epub-highlights")
        checkPanel("Reader preferences", EpubPreferencesSheetTag)
    }

    @Test
    fun controlsFollowNestedJumpAndSeekWithoutMovingOnDismiss() {
        val item = sampleEpubItem("epub-nested-contents")
        val nested = "Typography and the unusually long title of a subsection that needs several lines in Contents"
        val document = sampleEpubUri(item, nestedTitle = nested)
        val session = ReaderSessionSnapshot(
            itemId = item.id,
            preferences = mapOf(
                EpubLayoutModeKey to EpubReaderLayoutMode.Scroll.name,
                EpubLayoutOverrideKey to "true",
            ),
        )
        val store = FakeReaderSessionStore(mapOf(item.id to session))
        var finishes = 0
        composeRule.setContent {
            EpubReaderScreen(
                item = item,
                sessionStore = store,
                documentUri = document,
                onBack = {},
                onCompletionRequested = { finishes++ },
            )
        }
        waitForReaderReady(expectControls = false)
        tapViewportAtCenter()
        val contents = composeRule.onNodeWithContentDescription("Table of contents")
        val slider = composeRule.onNodeWithContentDescription("Reading position")
        fun percentage(): String = slider.fetchSemanticsNode().config[SemanticsProperties.StateDescription]
        fun awaitTitle(title: String) {
            composeRule.waitUntil(timeoutMillis = 10_000) {
                composeRule.onAllNodesWithText(title, substring = true).fetchSemanticsNodes().isNotEmpty()
            }
        }
        awaitTitle("Chapter 1 · Opening")
        val initial = percentage()
        contents.performClick()
        composeRule.onNodeWithText("Opening").assertIsSelected()
        composeRule.onNodeWithText("Chapter 1 of 3").assertExists()
        composeRule.onNodeWithContentDescription("Close").performClick()
        composeRule.onNodeWithTag(EpubTocSheetTag).assertDoesNotExist()
        assertEquals(initial, percentage())
        contents.performClick()
        composeRule.onNodeWithText(nested).performScrollTo().performClick()
        awaitTitle("Chapter 2")
        composeRule.waitUntil(timeoutMillis = 10_000) { percentage() != initial }
        contents.performClick()
        composeRule.onNodeWithText("Chapter 2 of 3").assertExists()
        composeRule.onNodeWithText(nested).assertIsSelected()
        composeRule.onNodeWithContentDescription("Close").performClick()
        slider.performSemanticsAction(SemanticsActions.SetProgress) { it(0f) }
        awaitTitle("Chapter 1 · Opening")
        assertEquals(initial, percentage())
        contents.performClick()
        composeRule.onNodeWithText("Opening").assertIsSelected()
        composeRule.onNodeWithContentDescription("Close").performClick()
        composeRule.runOnIdle { assertEquals(0, finishes) }
        finishAtTheEnd()
        composeRule.runOnIdle {
            assertEquals(1, finishes)
            val finished = requireNotNull(store.getProgress(item))
            assertTrue(finished.isFinished)
            assertEquals(1.0, finished.percent)
        }
    }

    /** Only the book's end offers it, so no page in the middle finishes a book by accident. */
    private fun finishAtTheEnd() {
        composeRule.onNodeWithContentDescription("Finish book").assertDoesNotExist()
        composeRule.onNodeWithContentDescription("Reading position")
            .performSemanticsAction(SemanticsActions.SetProgress) { it(1f) }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithContentDescription("Finish book").fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.onNodeWithContentDescription("Finish book").performClick()
    }

    private fun waitForReaderReady(expectControls: Boolean = true) {
        composeRule.waitUntil(timeoutMillis = 20_000) {
            // Opening no longer persists progress. Readiness must observe the live navigator.
            composeRule.activity.supportFragmentManager.fragments
                .filterIsInstance<EpubNavigatorFragment>()
                .any { it.isAdded && it.currentLocator.value.locations.position != null }
        }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderSurfaceTag).fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderViewportTag).fetchSemanticsNodes().isNotEmpty()
        }
        if (expectControls) composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderOverlayTag).fetchSemanticsNodes().isNotEmpty()
        }
        composeRule.waitForIdle()
    }

    private fun hideOverlay() {
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertExists()
        tapViewportAtCenter()
        composeRule.waitUntil(timeoutMillis = 10_000) {
            composeRule.onAllNodesWithTag(EpubReaderOverlayTag).fetchSemanticsNodes().isEmpty()
        }
        composeRule.onNodeWithTag(EpubReaderOverlayTag).assertDoesNotExist()
    }

    private fun tapViewportAtTopEdge() {
        composeRule.onNodeWithTag(EpubReaderViewportTag).performTouchInput {
            click(
                Offset(
                    x = center.x,
                    y = 1f,
                ),
            )
        }
        composeRule.waitForIdle()
    }

    private fun tapViewportAtBottomEdge() {
        composeRule.onNodeWithTag(EpubReaderViewportTag).performTouchInput {
            click(
                Offset(
                    x = center.x,
                    y = center.y * 2f - 1f,
                ),
            )
        }
        composeRule.waitForIdle()
    }

    private fun tapViewportAtCenter() {
        composeRule.onNodeWithTag(EpubReaderViewportTag).performTouchInput {
            click(
                Offset(
                    x = center.x,
                    y = center.y,
                ),
            )
        }
        composeRule.waitForIdle()
    }

    private fun openLayoutMenu() {
        composeRule.onNodeWithContentDescription("Reader preferences").performClick()
        val layoutTab = composeRule.onAllNodes(hasText("Layout") and hasClickAction())
        if (layoutTab.fetchSemanticsNodes().isNotEmpty()) layoutTab.onFirst().performClick()
        composeRule.onAllNodesWithText("Auto").onLast().performScrollTo().assertExists()
    }

    private fun expectedDefaultLayoutMode(): EpubReaderLayoutMode {
        val configuration = composeRule.activity.resources.configuration
        val isLandscape = when (configuration.orientation) {
            Configuration.ORIENTATION_LANDSCAPE -> true
            Configuration.ORIENTATION_PORTRAIT -> false
            else -> configuration.screenWidthDp > configuration.screenHeightDp
        }
        return if (isLandscape) {
            EpubReaderLayoutMode.DoublePage
        } else {
            EpubReaderLayoutMode.SinglePage
        }
    }
}

@androidx.compose.runtime.Composable
internal fun LightThemeTestSurface(
    content: @androidx.compose.runtime.Composable () -> Unit,
) {
    MaterialTheme(
        colorScheme = lightColorScheme(),
        content = content,
    )
}

// The reader no longer stands in a generated book for a missing file, so the tests hand it one.
private fun sampleEpubUri(item: ReadableItem, nestedTitle: String? = null): Uri = Uri.fromFile(
    runBlocking {
        ensureSampleEpubFile(
            context = InstrumentationRegistry.getInstrumentation().targetContext,
            nestedTitle = nestedTitle,
            item = item,
        )
    },
)

internal fun sampleEpubItem(
    id: String = "epub-edge-top",
): ReadableItem = ReadableItem(
    id = id,
    sourceType = SourceType.KAVITA,
    libraryId = "epub",
    remoteId = id,
    isLocalImport = false,
    title = "EPUB Edge Test",
    format = FormatType.EPUB,
    description = "Instrumentation smoke test for EPUB edge taps.",
    coverUrl = null,
)

internal class FakeReaderSessionStore : ReaderSessionStore {
    constructor(
        initialSessions: Map<String, ReaderSessionSnapshot> = emptyMap(),
    ) {
        sessionState.value = initialSessions
    }

    override val isHydratedFlow: StateFlow<Boolean> = MutableStateFlow(true)
    private val progressState = MutableStateFlow<Map<String, ReaderProgressSnapshot>>(emptyMap())
    override val progressByItemIdFlow: StateFlow<Map<String, ReaderProgressSnapshot>> = progressState
    private val sessionState = MutableStateFlow<Map<String, ReaderSessionSnapshot>>(emptyMap())
    override val sessionByItemIdFlow: StateFlow<Map<String, ReaderSessionSnapshot>> = sessionState

    override fun getProgress(item: ReadableItem): ReaderProgressSnapshot? = progressState.value[item.id]

    override fun saveProgress(
        item: ReadableItem,
        locator: ReaderLocator,
        isFinished: Boolean,
        isExplicitUnreadReset: Boolean,
        syncState: SyncState,
        pageCount: Int?,
        updatedAtEpochMillis: Long,
    ) {
        progressState.value = progressState.value + (
            item.id to ReaderProgressSnapshot(
                itemId = item.id,
                locatorType = locator.locatorType,
                page = locator.page,
                cfi = locator.cfi,
                percent = locator.percent,
                isFinished = isFinished,
                isExplicitUnreadReset = isExplicitUnreadReset,
                syncState = syncState,
                updatedAtEpochMillis = updatedAtEpochMillis,
            )
        )
        if (pageCount != null) {
            updateSession(item = item, pageCount = pageCount)
        }
    }

    override fun getSession(item: ReadableItem): ReaderSessionSnapshot? = sessionState.value[item.id]

    override suspend fun replaceProgressIfCurrent(
        expected: ReaderProgressSnapshot,
        replacement: ReaderProgressSnapshot?,
    ): Boolean {
        val current = progressState.value[expected.itemId] ?: return false
        if (current != expected) return false
        progressState.value = if (replacement == null) {
            progressState.value - expected.itemId
        } else {
            progressState.value + (expected.itemId to replacement)
        }
        return true
    }

    override fun updateSession(
        itemId: String,
        pageCount: Int?,
        preferences: Map<String, String>,
    ) {
        val current = sessionState.value[itemId] ?: ReaderSessionSnapshot(itemId = itemId)
        sessionState.value = sessionState.value + (
            itemId to current.copy(
                pageCount = pageCount ?: current.pageCount,
                preferences = current.preferences + preferences,
            )
        )
    }

    override fun clearProgress(itemId: String) {
        progressState.value = progressState.value - itemId
    }

    override fun clearItem(itemId: String) {
        clearProgress(itemId)
        sessionState.value = sessionState.value - itemId
    }

    override fun restoreItem(itemId: String) = Unit
}
