package com.example.unifiedreader

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.content.pm.ApplicationInfo
import android.graphics.PointF
import android.os.Build
import android.os.SystemClock
import android.view.InputDevice
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.webkit.WebView
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.network.buildHttpClient
import com.example.unifiedreader.feature.reader.core.ReaderOpeningLayerTag
import com.example.unifiedreader.feature.translation.DeepLClient
import com.example.unifiedreader.feature.translation.DeepLException
import com.example.unifiedreader.feature.translation.DeepLFailure
import com.example.unifiedreader.feature.translation.DeepLKeyStore
import com.example.unifiedreader.feature.translation.TranslationEngine
import com.example.unifiedreader.feature.translation.TranslationPreferences
import com.example.unifiedreader.feature.translation.TranslationPreferencesStore
import com.example.unifiedreader.feature.translation.offlineTranslationReview
import io.ktor.client.request.HttpRequestPipeline
import java.io.File
import java.util.concurrent.atomic.AtomicReference
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import org.json.JSONArray
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

/** Only the local Tide Log fixture on an onboarded disposable emulator. No live model or provider. */
class LoopReaderTranslationWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()

    @Test
    fun translateSelectedWord() = exerciseWord(openOnSelect = true)

    @Test
    fun manualSelectionToolbar() = exerciseWord(openOnSelect = false)

    private fun exerciseWord(openOnSelect: Boolean) {
        assumeTrue(InstrumentationRegistry.getArguments().getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        assumeTrue(instrumentation.targetContext.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        val stores = OfflineTideLanguage(openOnSelect)
        val client = buildHttpClient()
        client.requestPipeline.intercept(HttpRequestPipeline.Before) {
            throw DeepLException(DeepLFailure.LimitReached)
        }
        try {
            val service = offlineTranslationReview(stores, stores, scope, DeepLClient(client), stores)
            withTranslation(service) { activity ->
                openOfflineDocument(compose, "Tide Log.epub")
                markerPosition(activity)
                val opening = compose.onAllNodes(hasTestTag(ReaderOpeningLayerTag), useUnmergedTree = true)
                compose.waitUntil(30_000) { opening.fetchSemanticsNodes().isEmpty() }
                val added = compose.onAllNodes(hasText("Added to Local"))
                compose.waitUntil(20_000) { added.fetchSemanticsNodes().isEmpty() }
                instrumentation.uiAutomation.waitForIdle(500, 8_000)
                captureTranslation("tide")
                longPress(markerPosition(activity))
                if (!openOnSelect) {
                    instrumentation.uiAutomation.waitForIdle(800, 8_000)
                    captureTranslation("selection")
                    check(compose.onAllNodes(hasText("balise")).fetchSemanticsNodes().isEmpty())
                    returnToLibrary()
                    return@withTranslation
                }
                find("balise").assertIsDisplayed()
                captureTranslation("translate")
                find("Open full").performClick()
                find("Copy translation").assertIsDisplayed()
                captureFullPanel()
                chooseProviderAndLanguage()
                openChooserIfAvailable()
                returnToLibrary()
            }
        } finally {
            scope.cancel()
            client.close()
        }
    }

    private fun captureFullPanel() {
        val root = instrumentation.targetContext.cacheDir
        val compact = File(root, "loop-update-translate.png")
        val expanded = File(root, "loop-update-full.png")
        if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
        val initial = compact.readBytes()
        // The accessibility tree can lead SurfaceFlinger by several frames on a busy AVD.
        compose.waitUntil(15_000) {
            compose.waitForIdle()
            instrumentation.waitForIdleSync()
            captureTranslation("full")
            !initial.contentEquals(expanded.readBytes())
        }
        instrumentation.uiAutomation.waitForIdle(900, 8_000)
        captureTranslation("full")
        check(!initial.contentEquals(expanded.readBytes()))
    }

    private fun returnToLibrary() {
        val tab = compose.onAllNodes((hasText("Library") or hasContentDescription("Library")) and hasClickAction())
        repeat(3) {
            if (tab.fetchSemanticsNodes().isNotEmpty()) return
            check(instrumentation.uiAutomation.rootInActiveWindow?.packageName == instrumentation.targetContext.packageName)
            instrumentation.sendKeyDownUpSync(KeyEvent.KEYCODE_BACK)
            compose.waitForIdle()
            instrumentation.uiAutomation.waitForIdle(500, 8_000)
        }
        compose.waitUntil(10_000) { tab.fetchSemanticsNodes().isNotEmpty() }
    }

    private fun chooseProviderAndLanguage() {
        find("This device").performClick()
        find("DeepL").performClick()
        find("DeepL's characters", partial = true).assertIsDisplayed()
        captureTranslation("fallback")
        find("This device").performClick()
        val local = compose.onAllNodes(hasText("This device"))
        compose.waitUntil(10_000) { local.fetchSemanticsNodes().size >= 2 }
        local[local.fetchSemanticsNodes().lastIndex].performClick()
        find("French").performClick()
        find("Choose language").assertIsDisplayed()
        find("Italian").assertIsDisplayed()
        find("Italiano").assertIsDisplayed()
        captureTranslation("language")
        find("Italian").performClick()
        find("Download").assertIsDisplayed()
        captureTranslation("model")
        find("Download").performClick()
        find("Try again").assertIsDisplayed()
        captureTranslation("transfail")
        find("Try again").performClick()
        find("Copy translation").assertIsDisplayed()
        find("segnale").assertIsDisplayed()
    }

    private fun openChooserIfAvailable() {
        // A single target would receive the selection immediately. Never hand off to another app.
        val manager = instrumentation.targetContext.packageManager
        val intent = Intent(Intent.ACTION_PROCESS_TEXT).setType("text/plain")
        val candidates = manager.queryIntentActivities(intent, 0)
        val fixtures = candidates.filter { it.activityInfo.packageName == instrumentation.context.packageName }
        check(fixtures.map { it.activityInfo.name }.distinct().size >= 2) { "Both test resolver entries are required" }
        val automation = instrumentation.uiAutomation
        find("Open in…").performClick()
        compose.waitUntil(10_000) {
            automation.rootInActiveWindow?.packageName?.toString() in chooserPackages
        }
        try {
            captureTranslation("share", system = true)
        } finally {
            automation.performGlobalAction(AccessibilityService.GLOBAL_ACTION_BACK)
        }
        find("Copy translation").assertIsDisplayed()
    }

    private fun find(text: String, partial: Boolean = false) =
        compose.onAllNodes(hasText(text, substring = partial)).also { nodes ->
            compose.waitUntil(20_000) { nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty() }
        }.onFirst()

    /** Read the laid-out word's bounds, then exercise the actual Android long-press gesture. */
    private fun markerPosition(activity: ActivityScenario<MainActivity>): PointF {
        val result = AtomicReference<PointF>()
        compose.waitUntil(40_000) {
            activity.onActivity { host ->
                fun visit(view: View) {
                    if (!view.isShown) return
                    when (view) {
                        is WebView -> view.evaluateJavascript(MARKER_RECT) { value ->
                            if (value == null || value == "null") return@evaluateJavascript
                            val xy = JSONArray(value)
                            val origin = IntArray(2)
                            view.getLocationOnScreen(origin)
                            val x = origin[0] + xy.getDouble(0).toFloat() * view.width
                            val y = origin[1] + xy.getDouble(1).toFloat() * view.height
                            val display = host.resources.displayMetrics
                            if (x in 1f..display.widthPixels.toFloat() && y in 1f..display.heightPixels.toFloat()) {
                                result.set(PointF(x, y))
                            }
                        }
                        is ViewGroup -> for (i in 0 until view.childCount) visit(view.getChildAt(i))
                    }
                }
                visit(host.window.decorView)
            }
            result.get() != null
        }
        return checkNotNull(result.get())
    }

    private fun longPress(point: PointF) {
        val start = SystemClock.uptimeMillis()
        fun touch(action: Int) {
            val event = MotionEvent.obtain(start, SystemClock.uptimeMillis(), action, point.x, point.y, 0)
            event.source = InputDevice.SOURCE_TOUCHSCREEN
            try {
                instrumentation.sendPointerSync(event)
            } finally {
                event.recycle()
            }
        }
        touch(MotionEvent.ACTION_DOWN)
        SystemClock.sleep(ViewConfiguration.getLongPressTimeout().toLong() + 300L)
        touch(MotionEvent.ACTION_UP)
    }

    private companion object {
        const val MARKER_RECT = """(function() {
          const line = Array.from(document.querySelectorAll('p')).find(p => p.textContent.startsWith('Station 1.'));
          if (!line) return null;
          const node = line.firstChild, offset = node.textContent.indexOf('marker');
          if (offset < 0) return null;
          const range = document.createRange();
          range.setStart(node, offset); range.setEnd(node, offset + 6);
          const rect = range.getBoundingClientRect();
          if (!rect.width || !rect.height) return null;
          return [(rect.left + rect.width / 2) / window.innerWidth, (rect.top + rect.height / 2) / window.innerHeight];
        })()"""
    }
}

private class OfflineTideLanguage(openOnSelect: Boolean) : TranslationEngine, TranslationPreferencesStore, DeepLKeyStore {
    override val preferences = MutableStateFlow(TranslationPreferences(targetLanguage = "fr", openOnSelect = openOnSelect))
    override val key = flowOf<String?>("fixture:fx")
    override val supportedLanguages = setOf("en", "fr", "it")
    private val local = mutableSetOf("en", "fr")
    private var interrupted = false
    override suspend fun downloadedLanguages() = local.toSet()
    override suspend fun download(tag: String) {
        check(tag == "it")
        if (!interrupted) {
            interrupted = true
            throw java.io.IOException("Interrupted offline model transfer")
        }
        local.add(tag)
    }
    override suspend fun translate(text: String, from: String, to: String): String {
        check(from == "en" && to in local && "marker" in text)
        return if (text == "marker") {
            if (to == "fr") "balise" else "segnale"
        } else if (to == "fr") {
            "La balise à l’entrée de la crique dépassait les vagues de 21 pouces."
        } else {
            "Il segnale all’ingresso dell’insenatura si alzava di 21 pollici sopra le onde."
        }
    }
    override suspend fun update(transform: (TranslationPreferences) -> TranslationPreferences) {
        preferences.value = transform(preferences.value)
    }
    override suspend fun delete(tag: String) = error("No model deletion")
    override suspend fun save(key: String) = error("No key writes")
    override suspend fun clear() = error("No key deletion")
}
