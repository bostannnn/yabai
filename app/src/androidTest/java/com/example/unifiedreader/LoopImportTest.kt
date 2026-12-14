package com.example.unifiedreader

import android.net.Uri
import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.io.IOException
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Rule
import org.junit.Test

class LoopImportTest {
    @get:Rule val rule = createComposeRule()

    private val state = LocalBookImport()
    private val toasts = AppToastState()
    private val uri = Uri.parse("content://loop.invalid/document")
    private lateinit var scope: CoroutineScope
    private var picks = 0

    private fun show() {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                scope = rememberCoroutineScope()
                CompositionLocalProvider(LocalAppToastState provides toasts) {
                    Box {
                        LocalImportNotice(state, choose = { picks++ })
                        AppToastHost()
                    }
                }
            }
        }
    }

    @Test
    fun lostGrantOffersOneExplicitRepick() {
        show()
        val ready = CompletableDeferred<Unit>()
        rule.runOnIdle {
            scope.launch {
                state.read(uri, toasts) {
                    ready.await()
                    throw SecurityException("No read grant")
                }
            }
        }
        rule.onNodeWithText("Importing book…").assertIsDisplayed()
        ready.complete(Unit)
        rule.runOnIdle { assertEquals(0, picks) }
        rule.onNodeWithText("Choose file").performClick()
        rule.runOnIdle {
            assertEquals(1, picks)
            assertFalse(state.running)
            assertFalse(state.chooseAgain)
        }
    }

    @Test
    fun cancelledReadsHideActivityWithoutPromptingForFiles() {
        show()
        val reads = rule.runOnIdle {
            List(2) {
                scope.launch {
                    state.read(uri, toasts) {
                        try {
                            awaitCancellation()
                        } catch (cancelled: CancellationException) {
                            // Some providers surface cancellation as a failed read.
                            throw IOException("Read interrupted", cancelled)
                        }
                    }
                }
            }
        }
        rule.onNodeWithText("Importing book…").assertIsDisplayed()
        rule.runOnIdle { reads.first().cancel() }
        rule.onNodeWithText("Importing book…").assertIsDisplayed()
        rule.runOnIdle { reads.last().cancel() }
        rule.onNodeWithText("Importing book…").assertDoesNotExist()
        rule.onNodeWithText("Choose file").assertDoesNotExist()
        rule.runOnIdle { assertEquals(0, picks) }
    }
}
