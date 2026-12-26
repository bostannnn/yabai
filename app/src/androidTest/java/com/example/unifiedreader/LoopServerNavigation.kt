package com.example.unifiedreader

import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.getOrNull
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasAnyDescendant
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.isDisplayed
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performScrollToNode

private fun tab(label: String) = SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Tab) and
    (hasText(label) or hasContentDescription(label)) and hasClickAction()

internal fun ComposeTestRule.openTab(label: String) = clickTab(tab(label), 20_000)

/** The dock returns after the keyboard closes. The rail names each library by its source. */
internal fun ComposeTestRule.openLibraryTab() = clickTab(tab("Library") or tab("Kavita"), 10_000)

private fun ComposeTestRule.clickTab(target: SemanticsMatcher, timeout: Long) {
    waitUntil(timeout) { shown(target) != null }
    checkNotNull(shown(target)).performClick()
    waitForIdle()
    checkNotNull(shown(target)).assertIsSelected()
}

/** The one on the screen: beside the rail the closed drawer names the same places. */
private fun ComposeTestRule.shown(target: SemanticsMatcher): SemanticsNodeInteraction? {
    val nodes = onAllNodes(target)
    return List(nodes.fetchSemanticsNodes().size) { nodes[it] }.firstOrNull { it.isDisplayed() }
}

internal fun ComposeTestRule.openDownloadsQueue(timeout: Long) {
    val button = hasContentDescription("Downloads", substring = true) and hasClickAction()
    waitUntil(timeout) { onAllNodes(button).fetchSemanticsNodes().isNotEmpty() }
    onNode(button).assertIsDisplayed().performClick()
}

internal fun ComposeTestRule.openAddServer() {
    val add = tab("Add")
    val picker = hasContentDescription("Choose library source") and hasText("Kavita") and hasClickAction()
    waitUntil(20_000) { shown(add or picker) != null }
    val inRail = shown(add)
    if (inRail != null) {
        inRail.performClick()
    } else {
        onNode(picker).assertIsDisplayed().performClick()
        val sheet = isDialog() and hasAnyDescendant(hasText("Source order"))
        waitUntil(60_000) { onAllNodes(sheet).fetchSemanticsNodes().isNotEmpty() }
        val row = hasText("Add a server") and hasClickAction() and hasAnyAncestor(sheet)
        onNode(row).performScrollTo().assertIsDisplayed().performClick()
    }
}

private fun hubRow(label: String): SemanticsMatcher {
    // Both the rail and the closed drawer also name the server.
    val heading = hasText("Settings") and SemanticsMatcher.keyIsDefined(SemanticsProperties.Heading)
    val hub = SemanticsMatcher.keyIsDefined(SemanticsProperties.VerticalScrollAxisRange) and hasAnyDescendant(heading)
    return hasText(label) and SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button) and hasAnyAncestor(hub)
}

internal fun ComposeTestRule.openSettingsRow(label: String) {
    val row = hubRow(label)
    waitUntil(20_000) { onAllNodes(row).fetchSemanticsNodes().isNotEmpty() }
    onNode(row).performScrollTo().assertIsEnabled().assertIsDisplayed().performClick()
}

internal fun ComposeTestRule.openKavitaFromSync() {
    // A top-level page beside the hub has no parent to go back to.
    if (onAllNodes(hubRow("Kavita")).fetchSemanticsNodes().isEmpty()) {
        onNodeWithContentDescription("Back").assertIsDisplayed().performClick()
    }
    openSettingsRow("Kavita")
}

internal val gridCard = SemanticsMatcher("Library grid card") {
    it.config.getOrNull(SemanticsProperties.TestTag)?.startsWith("library-grid-card-") == true
}

internal fun ComposeTestRule.scrollToCard(card: SemanticsMatcher) {
    val grid = hasScrollToIndexAction() and hasAnyDescendant(gridCard)
    waitUntil(20_000) { onAllNodes(grid, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty() }
    onNode(grid, useUnmergedTree = true).performScrollToNode(card)
}
