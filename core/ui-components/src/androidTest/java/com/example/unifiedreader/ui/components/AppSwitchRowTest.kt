package com.example.unifiedreader.ui.components

import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertCountEquals
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOff
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertTextEquals
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.isToggleable
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performTouchInput
import androidx.test.ext.junit.runners.AndroidJUnit4
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class AppSwitchRowTest {
    @get:Rule
    val rule = createComposeRule()

    private val button = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button)
    private val switch = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Switch)

    @Test
    fun decorativeSwitchLeavesOneButtonWithBothLines() {
        var clicks = 0
        rule.setContent {
            AppSwitchRow(
                title = "Collections",
                supporting = "2 groups of series",
                checked = true,
                modifier = Modifier.testTag("setting"),
                onClick = { clicks++ },
            )
        }
        val row = rule.onNodeWithTag("setting")
        row.assert(button).assertHasClickAction().assertTextEquals("Collections", "2 groups of series")
        rule.onAllNodes(hasClickAction(), useUnmergedTree = true).assertCountEquals(1)
        rule.onNode(isToggleable(), useUnmergedTree = true).assertDoesNotExist()
        row.performClick()
        rule.runOnIdle { assertEquals(1, clicks) }
    }

    @Test
    fun rowAndInteractiveSwitchEachDispatchOnlyTheirOwnTap() {
        val calls = mutableListOf<String>()
        rule.setContent {
            AppSwitchRow(
                title = "Hide finished",
                checked = false,
                onClick = { calls += "row" },
                onCheckedChange = { calls += "switch $it" },
            )
        }
        val row = rule.onNodeWithText("Hide finished")
        row.assert(button).assertHasClickAction()
        val toggle = rule.onNode(switch)
        toggle.assertHasClickAction().assertIsOff()
        row.performTouchInput { click() }
        rule.runOnIdle { assertEquals(listOf("row"), calls) }
        toggle.performTouchInput { click() }
        rule.runOnIdle { assertEquals(listOf("row", "switch true"), calls) }
    }

    @Test
    fun disabledRowAndSwitchIgnoreTouches() {
        var clicks = 0
        rule.setContent {
            AppSwitchRow(
                title = "Keep downloaded",
                checked = true,
                enabled = false,
                onClick = { clicks++ },
                onCheckedChange = { clicks++ },
            )
        }
        rule.onNode(button).assertIsNotEnabled().performTouchInput { click() }
        rule.onNode(switch).assertIsOn().assertIsNotEnabled().performTouchInput { click() }
        rule.runOnIdle { assertEquals(0, clicks) }
    }

    @Test
    fun disabledDecorativeSwitchStillHasOnlyTheDisabledRow() {
        var clicks = 0
        rule.setContent {
            AppSwitchRow(
                title = "Check for updates daily",
                checked = false,
                enabled = false,
                onClick = { clicks++ },
            )
        }
        rule.onNode(isToggleable(), useUnmergedTree = true).assertDoesNotExist()
        rule.onNode(button).assertIsNotEnabled().performTouchInput { click() }
        rule.runOnIdle { assertEquals(0, clicks) }
    }

    @Test
    fun downloadRowKeepsTheOriginalTextAndSwitchBounds() {
        val original = mutableStateOf(true)
        val title = "Keep the next 3 downloaded"
        val line = "Quiet Engines is ready."
        rule.setContent {
            if (original.value) {
                AppSettingsRow(
                    title = title,
                    supporting = line,
                    icon = AppIcons.Download,
                    onClick = {},
                    showChevron = false,
                    trailing = { AppSwitch(checked = true, onCheckedChange = {}) },
                )
            } else {
                AppSwitchRow(
                    title = title,
                    supporting = line,
                    icon = AppIcons.Download,
                    checked = true,
                    onClick = {},
                    onCheckedChange = {},
                )
            }
        }
        fun bounds() = listOf(
            rule.onNode(button).fetchSemanticsNode().boundsInRoot,
            rule.onNodeWithText(title, useUnmergedTree = true).fetchSemanticsNode().boundsInRoot,
            rule.onNodeWithText(line, useUnmergedTree = true).fetchSemanticsNode().boundsInRoot,
            rule.onNode(switch).fetchSemanticsNode().boundsInRoot,
        )
        val expected = bounds()
        rule.runOnIdle { original.value = false }
        assertEquals(expected, bounds())
    }
}
