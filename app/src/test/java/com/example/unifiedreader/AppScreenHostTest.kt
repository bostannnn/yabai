package com.example.unifiedreader

import android.content.ComponentName
import android.content.Context
import androidx.activity.ComponentActivity
import androidx.compose.animation.EnterExitState
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.tween
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.v2.createAndroidComposeRule
import androidx.test.core.app.ApplicationProvider
import com.example.unifiedreader.ui.components.AppScreenHost
import com.example.unifiedreader.ui.components.AppScreenTransition
import com.example.unifiedreader.ui.components.LocalAppScreenVisibility
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.ExternalResource
import org.junit.rules.RuleChain
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows.shadowOf
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class AppScreenHostTest {
    private val compose = createAndroidComposeRule<ComponentActivity>()

    @get:Rule
    val rules: RuleChain = RuleChain.outerRule(object : ExternalResource() {
        override fun before() {
            val context = ApplicationProvider.getApplicationContext<Context>()
            shadowOf(context.packageManager).addActivityIfNotPresent(ComponentName(context, ComponentActivity::class.java))
        }
    }).around(compose)

    private var screen by mutableStateOf("A")
    private val pages = mutableMapOf<String, String>()

    @Test
    fun `within keeps the outgoing page until the longer entrance finishes`() {
        show(AppScreenTransition.Within)
        change("B")
        compose.runOnIdle { assertEquals(mapOf("A" to "frame A", "B" to "frame B"), pages) }
        finish("B")
    }

    @Test
    fun `a second push ends on the last page and each leaving page keeps its own frame`() {
        show(AppScreenTransition.Within)
        change("B")
        change("C")
        compose.runOnIdle {
            assertTrue("C" in pages)
            pages.forEach { (key, frame) -> assertEquals("frame $key", frame) }
        }
        finish("C")
    }

    @Test
    fun `returning during a push restores just the original page`() {
        show(AppScreenTransition.Within)
        change("B")
        change("A")
        finish("A")
    }

    @Test
    fun `none is still a cut`() {
        show(AppScreenTransition.None)
        change("B")
        compose.runOnIdle { assertEquals(mapOf("B" to "frame B"), pages) }
    }

    private fun show(kind: AppScreenTransition) {
        compose.setContent {
            AppScreenHost(screen = screen, frame = "frame $screen", transitionFor = { _, _ -> kind }) { shown, frame ->
                LocalAppScreenVisibility.current?.transition?.animateFloat(
                    transitionSpec = { tween(if (targetState == EnterExitState.Visible) 800 else 80) },
                    label = "inside",
                ) { if (it == EnterExitState.Visible) 1f else 0f }
                SideEffect { pages[shown] = frame }
                DisposableEffect(shown) { onDispose { pages.remove(shown) } }
            }
        }
        compose.waitForIdle()
        compose.mainClock.autoAdvance = false
    }

    private fun change(to: String) {
        compose.runOnIdle { screen = to }
        compose.waitForIdle()
        compose.mainClock.advanceTimeUntil(timeoutMillis = 1000) { to in pages }
        compose.waitForIdle()
        compose.mainClock.advanceTimeBy(250)
    }

    private fun finish(last: String) {
        compose.mainClock.advanceTimeBy(1500)
        compose.runOnIdle { assertEquals(mapOf(last to "frame $last"), pages) }
    }
}
