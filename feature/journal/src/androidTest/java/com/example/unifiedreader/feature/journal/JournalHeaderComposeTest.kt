package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.requiredWidth
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.test.getUnclippedBoundsInRoot
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class JournalHeaderComposeTest {
    @get:Rule
    val rule = createComposeRule()

    @Test
    fun largePhoneTextStacksTheSwitches() {
        header(360.dp, compact = true, scale = 2f)
        assertTrue(top("Month") > top("Overview"))
    }

    @Test
    fun landscapeWithMenuMeasuresOnlyTheRemainingWidth() {
        header(640.dp, compact = false, scale = 2f, menu = 56.dp)
    }

    @Test
    fun uprightTabletKeepsTheFullPeriodAboveThePair() {
        header(600.dp, compact = false, scale = 1f)
        assertEquals(top("Overview"), top("Month"))
    }

    @Test
    fun wideTabletKeepsTheNaturalSwitchesBesideThePeriod() {
        header(1140.dp, compact = false, scale = 1f, inline = true)
        assertEquals(top("Overview"), top("Month"))
    }

    private fun header(width: Dp, compact: Boolean, scale: Float, menu: Dp = 0.dp, inline: Boolean = false) {
        val title = "September 2026"
        val now = System.currentTimeMillis()
        rule.setContent {
            val density = Density(LocalDensity.current.density, fontScale = scale)
            CompositionLocalProvider(LocalDensity provides density) {
                MaterialTheme {
                    JournalHeader(
                        title, rememberJournalSelection(now, now), true, true, {}, {}, compact,
                        Modifier.requiredWidth(width).padding(horizontal = if (compact) 16.dp else 24.dp).padding(start = menu),
                    )
                }
            }
        }
        val period = layout(title)
        assertEquals(if (compact) 28.sp else 36.sp, period.layoutInput.style.fontSize)
        val titleBottom = rule.onNodeWithText(title).getUnclippedBoundsInRoot().bottom
        assertEquals(inline, top("Overview") < titleBottom)
        for (label in listOf("Overview", "Days", "Month", "Year")) {
            val text = layout(label)
            assertEquals(1, text.lineCount)
            assertTrue(text.layoutInput.style.fontSize >= 12.sp)
        }
    }

    private fun top(text: String) = rule.onNodeWithText(text, useUnmergedTree = true).getUnclippedBoundsInRoot().top

    private fun layout(text: String): TextLayoutResult {
        val results = mutableListOf<TextLayoutResult>()
        rule.onNodeWithText(text, useUnmergedTree = true)
            .performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(results) }
        return results.single().also { assertFalse(text, it.hasVisualOverflow) }
    }
}
