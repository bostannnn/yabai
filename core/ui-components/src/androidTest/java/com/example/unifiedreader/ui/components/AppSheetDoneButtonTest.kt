package com.example.unifiedreader.ui.components

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.text.TextLayoutResult
import androidx.compose.ui.text.font.FontWeight
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AppSheetDoneButtonTest {
    @get:Rule
    val rule = createComposeRule()

    private val button = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button)

    @Test
    fun doneIsOneEnabledButtonAndDispatchesOnce() {
        var clicks = 0
        rule.setContent { AppSheetDoneButton(onClick = { clicks++ }) }
        rule.onAllNodes(hasClickAction(), useUnmergedTree = true).assertCountEquals(1)
        rule.onNode(button).assertTextEquals("Done").assertIsEnabled().assertHasClickAction().performClick()
        rule.runOnIdle { assertEquals(1, clicks) }
    }

    @Test
    fun disabledDoneIgnoresTouches() {
        var clicks = 0
        rule.setContent { AppSheetDoneButton(onClick = { clicks++ }, enabled = false) }
        rule.onNode(button).assertTextEquals("Done").assertIsNotEnabled().performTouchInput { click() }
        rule.runOnIdle { assertEquals(0, clicks) }
    }

    @Test
    fun tagSortAndListsOverviewKeepTheirBoldLabelAndBounds() {
        assertSameFooter(
            original = {
                AppButton(
                    onClick = {},
                    modifier = Modifier.fillMaxWidth().padding(AppLayout.inset).heightIn(min = AppButtonDefaults.height),
                ) {
                    Text("Done", fontWeight = FontWeight.Bold)
                    Icon(AppIcons.Check, null, Modifier.padding(start = AppLayout.headingGap))
                }
            },
            replacement = { AppSheetDoneButton(onClick = {}) },
        )
    }

    @Test
    fun listOrderKeepsTheButtonLabelStyleAndBounds() {
        assertSameFooter(
            original = {
                AppButton(onClick = {}, modifier = Modifier.fillMaxWidth().padding(AppLayout.inset)) {
                    Text("Done")
                    Icon(AppIcons.Check, null, Modifier.padding(start = AppLayout.headingGap))
                }
            },
            replacement = { AppSheetDoneButton(onClick = {}, fontWeight = null) },
        )
    }

    private fun assertSameFooter(original: @Composable () -> Unit, replacement: @Composable () -> Unit) {
        val showOriginal = mutableStateOf(true)
        rule.setContent {
            Box(Modifier.testTag("footer")) {
                if (showOriginal.value) original() else replacement()
            }
        }
        val label = rule.onNodeWithText("Done", useUnmergedTree = true)
        fun bounds() = listOf(
            rule.onNodeWithTag("footer").fetchSemanticsNode().boundsInRoot,
            rule.onNode(button).fetchSemanticsNode().boundsInRoot,
            label.fetchSemanticsNode().boundsInRoot,
        )
        fun weight(): FontWeight? {
            val results = mutableListOf<TextLayoutResult>()
            label.performSemanticsAction(SemanticsActions.GetTextLayoutResult) { it(results) }
            return results.single().layoutInput.style.fontWeight
        }
        val expectedBounds = bounds()
        val expectedWeight = weight()
        rule.runOnIdle { showOriginal.value = false }
        assertEquals(expectedBounds, bounds())
        assertEquals(expectedWeight, weight())
    }
}
