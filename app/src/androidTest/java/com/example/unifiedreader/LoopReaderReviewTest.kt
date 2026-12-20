package com.example.unifiedreader

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.reader.core.ReaderChrome
import com.example.unifiedreader.feature.reader.core.ReaderHost
import com.example.unifiedreader.feature.reader.core.ReaderNavigationActions
import com.example.unifiedreader.feature.reader.core.ReaderOpenStatus
import com.example.unifiedreader.feature.reader.core.ReaderOpeningStep
import com.example.unifiedreader.feature.reader.core.ReaderScreenFactory
import com.example.unifiedreader.feature.reader.core.ReportReaderOpening
import com.example.unifiedreader.feature.reader.epub.EpubReviewHost
import com.example.unifiedreader.feature.reader.epub.EpubReviewNote
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.feature.translation.DeepLFailure
import com.example.unifiedreader.feature.translation.ReaderTextSelection
import com.example.unifiedreader.feature.translation.ReaderTranslationReviewHost
import com.example.unifiedreader.feature.translation.TextSelectionTranslation
import com.example.unifiedreader.feature.translation.TranslationEngine
import com.example.unifiedreader.feature.translation.TranslationFailure
import com.example.unifiedreader.feature.translation.TranslationLanguages
import com.example.unifiedreader.feature.translation.TranslationPhase
import com.example.unifiedreader.feature.translation.TranslationPreferences
import com.example.unifiedreader.feature.translation.TranslationPreferencesStore
import com.example.unifiedreader.feature.translation.TranslationState
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import kotlinx.coroutines.flow.MutableStateFlow
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Assume.assumeTrue
import org.junit.Test
import java.io.File

class LoopReaderReviewTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun restoringPage() {
        val factory = object : ReaderScreenFactory {
            override val chrome = ReaderChrome.Immersive
            override fun supports(item: ReadableItem) = true

            @Composable
            override fun Content(item: ReadableItem, onBack: () -> Unit, navigationActions: ReaderNavigationActions) {
                ReportReaderOpening(ReaderOpenStatus.Opening(ReaderOpeningStep.FindingPage))
            }
        }
        showOpening(listOf(factory))
        rule.onRoot().captureLoop("opening")
    }

    @Test
    fun noRegisteredReader() {
        showOpening(emptyList())
        rule.onRoot().captureLoop("unsupported")
    }

    private fun showOpening(factories: List<ReaderScreenFactory>) {
        val item = ReadableItem(
            id = "book", sourceType = SourceType.LOCAL, libraryId = "test", remoteId = null,
            title = "Field Notes", format = FormatType.EPUB,
        )
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                ReaderHost(
                    item, factories, onBack = {},
                    cover = { book, modifier -> LibraryCover(book, modifier = modifier) },
                )
            }
        }
    }

    @Test
    fun contents() {
        launchReaderControls()
        rule.onRoot().captureLoop("chrome")
        rule.onNodeWithContentDescription("Table of contents").performClick()
        capture("chapters", "Contents")
    }

    @Test
    fun preferencesAndFonts() {
        launchReaderControls()
        rule.onNodeWithContentDescription("Reader preferences").performClick()
        capture("text", "Custom")
        rule.onNodeWithText("Spacing").performClick()
        capture("spacing", "Margins")
        rule.onNodeWithText("Page").performClick()
        capture("paper", "Hide page numbers")
        rule.onNodeWithText("Layout").performClick()
        capture("layout", "Pages")
        rule.onNodeWithText("Text").performClick()
        rule.onNodeWithText("Font").performClick()
        capture("fonts", "Serif")
    }

    @Test
    fun footnoteOpensLinkedNote() {
        var followed = false
        showPanel {
            Box(Modifier.fillMaxSize()) {
                EpubReviewNote("12. A short footnote from the book.", "notes.xhtml#n12") { followed = true }
            }
        }
        capture("note", "Go to note")
        rule.onNodeWithText("Go to note").performClick()
        rule.runOnIdle { assertTrue(followed) }
    }

    @Test
    fun selectionTranslation() {
        val selection = ReaderTextSelection("harbour", before = "The ", after = " was quiet.", bookLanguage = "en")
        val done = TranslationPhase.Done("port", "Le port était calme.")
        val phase = mutableStateOf<TranslationPhase>(done)
        val engine = OfflineEngine()
        val state = TranslationState(
            loaded = true, supported = engine.supportedLanguages, downloaded = setOf("en", "fr"),
            preferencesLoaded = true,
        )
        showPanel {
            val downloaded = if (phase.value is TranslationPhase.Done) state.downloaded else setOf("en")
            ReaderTranslationReviewHost(
                TextSelectionTranslation(selection, "en", "fr", phase.value),
                state.copy(downloaded = downloaded), engine, engine,
            )
        }
        capture("translate", "port")
        rule.onNodeWithText("Open full").performClick()
        capture("full", "Translation")
        rule.runOnIdle { phase.value = done.copy(fallback = DeepLFailure.LimitReached) }
        capture("fallback", "port")
        rule.runOnIdle { phase.value = TranslationPhase.NeedsDownload(listOf("fr")) }
        capture("model", "Download")
        rule.runOnIdle { phase.value = TranslationPhase.Failed(TranslationFailure.Download) }
        capture("transfail", "Try again")
        rule.onNodeWithText(TranslationLanguages.displayName("fr")).performClick()
        rule.onNode(isDialog()).captureLoop("language")
    }

    /** On the test AVD, Android may route straight to its only local PROCESS_TEXT handler. */
    @Test
    fun openSystemChooserAndCancel() {
        assumeTrue(InstrumentationRegistry.getArguments().getString("capture") == "true")
        assumeTrue(android.os.Build.MODEL.startsWith("sdk_gphone"))
        val engine = OfflineEngine()
        val state = TranslationState(
            loaded = true, supported = engine.supportedLanguages, downloaded = setOf("en", "fr"),
            preferencesLoaded = true,
        )
        val selection = ReaderTextSelection("harbour", before = "The ", after = " was quiet.", bookLanguage = "en")
        showPanel {
            ReaderTranslationReviewHost(
                TextSelectionTranslation(selection, "en", "fr", TranslationPhase.Done("port", "Le port était calme.")),
                state, engine, engine,
            )
        }
        rule.onNodeWithText("Open full").performClick()
        val instrumentation = InstrumentationRegistry.getInstrumentation()
        val automation = instrumentation.uiAutomation
        rule.onNodeWithText("Open in…").performClick()
        rule.waitUntil(timeoutMillis = 8_000) {
            val owner = automation.rootInActiveWindow?.packageName?.toString()
            owner == "android" || owner == "com.android.intentresolver" ||
                owner == "com.google.android.marvin.talkback"
        }
        try {
            automation.waitForIdle(300, 3_000)
            val image = checkNotNull(automation.takeScreenshot())
            File(instrumentation.targetContext.cacheDir, "share.png").outputStream().use {
                image.compress(Bitmap.CompressFormat.PNG, 100, it)
            }
        } finally {
            automation.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
        }
        rule.onNodeWithText("Copy translation").assertIsDisplayed()
    }

    private fun launchReaderControls() = showPanel {
        EpubReviewHost("Field Notes", listOf("The shore", "Lanterns", "The crossing", "The island", "Home"))
    }

    private fun showPanel(content: @Composable () -> Unit) {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground, content = content)
            }
        }
    }

    private fun capture(scene: String, text: String) {
        rule.onNodeWithText(text).assertIsDisplayed()
        rule.onRoot().captureLoop(scene)
    }
}

private class OfflineEngine : TranslationEngine, TranslationPreferencesStore {
    override val preferences = MutableStateFlow(TranslationPreferences(targetLanguage = "fr"))
    override val supportedLanguages = setOf("en", "fr", "it", "de", "ja")
    override suspend fun downloadedLanguages() = setOf("en", "fr")
    override suspend fun download(tag: String) = Unit
    override suspend fun delete(tag: String) = Unit
    override suspend fun translate(text: String, from: String, to: String) = error("No live translations")
    override suspend fun update(transform: (TranslationPreferences) -> TranslationPreferences) {
        preferences.value = transform(preferences.value)
    }
}
