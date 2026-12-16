package com.example.unifiedreader

import android.content.pm.ApplicationInfo
import android.graphics.Bitmap
import android.os.Build
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.createEmptyComposeRule
import androidx.compose.ui.test.onFirst
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import androidx.test.core.app.ActivityScenario
import androidx.test.platform.app.InstrumentationRegistry
import androidx.test.runner.lifecycle.ActivityLifecycleCallback
import androidx.test.runner.lifecycle.ActivityLifecycleMonitorRegistry
import androidx.test.runner.lifecycle.Stage
import com.example.unifiedreader.core.network.buildHttpClient
import com.example.unifiedreader.feature.translation.DeepLClient
import com.example.unifiedreader.feature.translation.DeepLException
import com.example.unifiedreader.feature.translation.DeepLFailure
import com.example.unifiedreader.feature.translation.DeepLKeyStore
import com.example.unifiedreader.feature.translation.TranslationEngine
import com.example.unifiedreader.feature.translation.TranslationPreferences
import com.example.unifiedreader.feature.translation.TranslationPreferencesStore
import com.example.unifiedreader.feature.translation.TranslationService
import com.example.unifiedreader.feature.translation.offlineTranslationReview
import io.ktor.client.request.HttpRequestPipeline
import java.io.File
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.flowOf
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

class LoopRejectedKeyWalkthrough {
    @get:Rule val compose = createEmptyComposeRule()
    private val instrumentation = InstrumentationRegistry.getInstrumentation()
    private val arguments = InstrumentationRegistry.getArguments()

    @Test
    fun rejectedTranslationKey() {
        assumeTrue(arguments.getString("loopOffline") == "true")
        assumeTrue(Build.MODEL.contains("sdk", ignoreCase = true) || Build.HARDWARE.startsWith("ranchu"))
        assumeTrue(instrumentation.targetContext.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0)
        val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
        val stores = IsolatedTranslationStores()
        val calls = AtomicInteger()
        val respond = CompletableDeferred<Unit>()
        val client = buildHttpClient()
        // Fail every request at the first phase, before it can reach the HTTP engine.
        client.requestPipeline.intercept(HttpRequestPipeline.Before) {
            calls.incrementAndGet()
            respond.await()
            throw DeepLException(DeepLFailure.KeyRefused)
        }
        try {
            val service = offlineTranslationReview(stores, stores, scope, DeepLClient(client), stores)
            withTranslation(service) {
                find(hasContentDescription("Settings") or hasText("Settings")).performClick()
                find(hasText("Translation")).performScrollTo().performClick()
                find(hasText("DeepL key")).performScrollTo().performClick()
                compose.waitUntil(20_000) { service.state.value.deepL.loaded && service.state.value.loaded }
                find(hasText("Check and save")).assertIsNotEnabled()
                captureTranslation("key")
                find(hasSetTextAction()).performTextInput("invalid")
                find(hasText("Check and save")).performClick()
                compose.waitUntil(10_000) { calls.get() == 1 }
                compose.onNode(hasText("Check and save")).assertDoesNotExist()
                compose.onNode(hasContentDescription("Close")).assertDoesNotExist()
                respond.complete(Unit)
                find(hasText("DeepL didn't accept this key", substring = true)).assertIsDisplayed()
                check(calls.get() == 1 && !service.state.value.deepL.hasKey)
                find(hasSetTextAction()).assertIsEnabled()
                captureTranslation("badkey")
                find(hasSetTextAction()).performTextInput("x")
                compose.onNode(hasText("DeepL didn't accept this key", substring = true)).assertDoesNotExist()
                find(hasText("Cancel")).performClick()
                find(hasText("No key saved")).assertIsDisplayed()
            }
        } finally {
            respond.cancel()
            scope.cancel()
            client.close()
        }
    }

    private fun find(matcher: SemanticsMatcher) = compose.onAllNodes(matcher).also { nodes ->
        compose.waitUntil(20_000) { nodes.fetchSemanticsNodes(atLeastOneRootRequired = false).isNotEmpty() }
    }.onFirst()

}

internal fun withTranslation(service: TranslationService, test: (ActivityScenario<MainActivity>) -> Unit) {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val factory = object : ViewModelProvider.Factory {
        override fun <T : ViewModel> create(modelClass: Class<T>): T {
            check(modelClass == AppTranslationViewModel::class.java)
            return modelClass.cast(AppTranslationViewModel(service))!!
        }
    }
    val monitor = ActivityLifecycleMonitorRegistry.getInstance()
    val callback = ActivityLifecycleCallback { activity, stage ->
        if (activity is MainActivity && stage == Stage.PRE_ON_CREATE) {
            ViewModelProvider(activity, factory)[AppTranslationViewModel::class.java]
        }
    }
    instrumentation.runOnMainSync { monitor.addLifecycleCallback(callback) }
    try {
        ActivityScenario.launch(MainActivity::class.java).use { activity ->
            activity.onActivity {
                check(ViewModelProvider(it)[AppTranslationViewModel::class.java].service === service)
            }
            test(activity)
        }
    } finally {
        instrumentation.runOnMainSync { monitor.removeLifecycleCallback(callback) }
    }
}

internal val chooserPackages = setOf("android", "com.android.intentresolver", "com.google.android.intentresolver")

internal fun captureTranslation(scene: String, system: Boolean = false) {
    val instrumentation = InstrumentationRegistry.getInstrumentation()
    val arguments = InstrumentationRegistry.getArguments()
    if (arguments.getString("capture") != "true") return
    val automation = instrumentation.uiAutomation
    automation.waitForIdle(400, 8_000)
    val owner = automation.rootInActiveWindow?.packageName?.toString()
    if (system) check(owner in chooserPackages)
    else check(owner == instrumentation.targetContext.packageName)
    val frame = requireNotNull(automation.takeScreenshot())
    try {
        File(instrumentation.targetContext.cacheDir, "loop-update-$scene.png").outputStream().use {
            check(frame.compress(Bitmap.CompressFormat.PNG, 100, it))
        }
    } finally {
        frame.recycle()
    }
}

private class IsolatedTranslationStores : TranslationEngine, TranslationPreferencesStore, DeepLKeyStore {
    override val preferences = MutableStateFlow(TranslationPreferences(targetLanguage = "fr"))
    override val supportedLanguages = setOf("en", "fr")
    override val key = flowOf<String?>(null)
    override suspend fun downloadedLanguages() = supportedLanguages
    override suspend fun download(tag: String) = error("No model download")
    override suspend fun delete(tag: String) = error("No model deletion")
    override suspend fun translate(text: String, from: String, to: String) = error("No translation")
    override suspend fun update(transform: (TranslationPreferences) -> TranslationPreferences) = error("No preferences")
    override suspend fun save(key: String) = error("No key writes")
    override suspend fun clear() = error("No key deletion")
}
