package com.example.unifiedreader

import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasSetTextAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode
import androidx.compose.ui.test.performSemanticsAction
import androidx.test.espresso.Espresso

/** A book that fails to open and opens again, and the end of a comic, of [LoopOfflineServerTest]. */
internal class LoopServerReader(
    private val rule: ComposeTestRule,
    private val waitFor: (String) -> Unit,
    private val capture: (String) -> Unit,
    private val fixture: (String) -> Unit,
) {
    fun bookFailure(title: String, mode: String, heading: String, action: String, scene: String) {
        val card = gridCard and hasAnyDescendant(hasText(title))
        rule.scrollToCard(card)
        val caption = hasText(title) and hasClickAction() and hasAnyAncestor(card)
        fixture(mode)
        // On a phone the second row's titles lie under the bottom bar, and a tap would land on the bar.
        rule.onNode(caption, useUnmergedTree = true).performScrollTo().performSemanticsAction(SemanticsActions.OnClick)
        // The pre-open dialog leaves the library and its own retry controls underneath.
        val error = hasTestTag("reader-error") and hasAnyDescendant(hasText(title))
        val primary = hasText(action) and hasClickAction() and hasAnyAncestor(error)
        rule.waitUntil(60_000) { rule.onAllNodes(primary).fetchSemanticsNodes().isNotEmpty() }
        val message = hasText(heading) and SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)
        rule.onNode(message and hasAnyAncestor(error)).performScrollTo().assertIsDisplayed()
        val button = rule.onNode(primary).performScrollTo().assertIsDisplayed().assertIsEnabled()
        capture(scene)
        fixture("ready")
        button.performClick()
    }

    fun inspectReconnect() {
        rule.waitUntil(12_000) { rule.onAllNodes(hasSetTextAction()).fetchSemanticsNodes().size >= 3 }
        check(rule.onAllNodesWithText("Your library is here").fetchSemanticsNodes().isEmpty())
        waitFor(HTTP_WARNING_MESSAGE)
        rule.onNodeWithText(HTTP_WARNING_MESSAGE).performScrollTo().assertIsDisplayed()
        capture("reader-reconnect")
        rule.onNodeWithContentDescription("Back").performClick()
        waitFor("Island Notes")
    }

    private val contentsSheet = hasTestTag("epub-toc-sheet")
    val lateCrossing = hasText("Late crossing") and hasClickAction() and hasAnyAncestor(contentsSheet)

    fun inspectReopenedEpub() {
        val viewport = hasTestTag("epub-reader-viewport")
        rule.waitUntil(30_000) {
            rule.onAllNodes(viewport, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
        }
        rule.waitUntil(30_000) {
            rule.onAllNodes(hasTestTag("reader-opening"), useUnmergedTree = true).fetchSemanticsNodes().isEmpty()
        }
        check(rule.onAllNodes(hasTestTag("reader-error"), useUnmergedTree = true).fetchSemanticsNodes().isEmpty())
        capture("reopened")
        val contents = hasContentDescription("Table of contents") and hasClickAction() and hasAnyAncestor(viewport)
        rule.onNode(contents).assertIsDisplayed().performClick()
        val sheet = contentsSheet and hasAnyDescendant(hasText("Contents")) and hasAnyDescendant(hasText("Chapter 1 of 2"))
        rule.waitUntil(60_000) { rule.onAllNodes(sheet).fetchSemanticsNodes().isNotEmpty() }
        val chapters = hasScrollToIndexAction() and hasAnyAncestor(sheet)
        rule.onNode(chapters).performScrollToNode(hasText("Late crossing"))
        capture("chapters")
    }

    fun inspectFinishedIssue() {
        waitFor("Your rating")
        // The card opens the editor on request. The sheet already shows it with the same words as a placeholder.
        val write = hasText("Write a review") and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button) and
            hasAnyAncestor(isDialog())
        val openEditor = rule.onAllNodes(write).fetchSemanticsNodes().isNotEmpty()
        if (openEditor) rule.onNode(write).performScrollTo().performClick()
        waitFor("Review")
        if (openEditor) Espresso.closeSoftKeyboard()
        rule.onNode(hasSetTextAction() and hasAnyAncestor(isDialog())).performScrollTo().assertIsDisplayed()
        waitFor("Connected services can sync reviews.")
        waitFor("Read next")
        val next = rule.onNodeWithText("Read next").performScrollTo().assertIsDisplayed()
        rule.onNodeWithText("Up next in Tidal Atlas").assertIsDisplayed()
        rule.onNodeWithText("Headlands").assertIsDisplayed()
        capture("end")
        next.performClick()
    }
}
