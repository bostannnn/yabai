package com.example.unifiedreader

import android.animation.ValueAnimator
import androidx.compose.foundation.layout.size
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.LoopAmbientField
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

class LoopAmbientTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun visibleLightMovesAndInactiveOrHighContrastLightIsStill() {
        val active = mutableStateOf(true)
        val theme = mutableStateOf(ThemeMode.Graphite)
        rule.mainClock.autoAdvance = false
        rule.setContent {
            UnifiedReaderTheme(theme.value) {
                LoopAmbientField(null, Modifier.size(300.dp, 200.dp), active.value)
            }
        }
        fun pixelsAfter(ms: Long): IntArray {
            rule.mainClock.advanceTimeBy(ms)
            val image = rule.onRoot().captureToImage().asAndroidBitmap()
            return IntArray(image.width * image.height).also {
                image.getPixels(it, 0, image.width, 0, 0, image.width, image.height)
            }
        }
        val before = pixelsAfter(250)
        val after = pixelsAfter(4500)
        if (ValueAnimator.areAnimatorsEnabled()) assertFalse(before.contentEquals(after))
        else assertTrue(before.contentEquals(after))
        rule.runOnIdle { active.value = false }
        assertTrue(pixelsAfter(250).contentEquals(pixelsAfter(3500)))
        rule.runOnIdle {
            active.value = true
            theme.value = ThemeMode.HighContrast
        }
        assertTrue(pixelsAfter(250).contentEquals(pixelsAfter(3500)))
    }
}
