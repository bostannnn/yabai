package com.example.unifiedreader

import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.SemanticsMatcher
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsEnabled
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.hasAnyAncestor
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasScrollToIndexAction
import androidx.compose.ui.test.hasTestTag
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.longClick
import androidx.compose.ui.test.onAllNodesWithText
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.unit.dp

/** The local catalog is held until the empty grid is visible and captured. */
internal fun ComposeTestRule.verifyLoadingGrid(
    card: SemanticsMatcher,
    capture: (String) -> Unit,
    release: () -> Unit,
) {
    val loading = hasTestTag("library-grid-loading")
    waitUntil(15_000) { onAllNodes(loading).fetchSemanticsNodes().isNotEmpty() }
    val placeholder = onNode(loading).assertIsDisplayed().fetchSemanticsNode().boundsInRoot
    onNodeWithText("Island Notes").assertDoesNotExist()
    android.os.SystemClock.sleep(2_000)
    capture("loading")
    release()
    waitUntil(30_000) { onAllNodesWithText("Island Notes").fetchSemanticsNodes().isNotEmpty() }
    onNode(loading).assertDoesNotExist()
    val first = onNode(card, useUnmergedTree = true)
    val initial = first.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
    capture("grid-ready")
    letAppRun(2_000)
    val settled = first.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
    capture("grid-settled")
    letAppRun(4_000)
    val hydrated = first.assertIsDisplayed().fetchSemanticsNode().boundsInRoot
    // A cover's picture carries its title; the drawn jacket that stands in for a missing one doesn't.
    listOf("Island Notes", "Northern Passage", "Offshore", "Small Craft").forEach { title ->
        val picture = hasContentDescription(title) and hasAnyAncestor(hasScrollToIndexAction())
        check(onAllNodes(picture, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()) { "$title has no cover" }
    }
    capture("grid-art")
    android.util.Log.i("LoopGrid", "placeholder=$placeholder initial=$initial settled=$settled hydrated=$hydrated")
    check(initial.topLeft == placeholder.topLeft) { "Placeholder starts at $placeholder, first card at $initial" }
    check(initial == settled && initial == hydrated) { "First card shifted from $initial to $settled or $hydrated" }
    val actions = hasContentDescription("More actions") and hasAnyAncestor(card)
    onNode(actions, useUnmergedTree = true).assertIsDisplayed().performTouchInput { longClick() }
    waitUntil(15_000) { onAllNodesWithText("Download").fetchSemanticsNodes().isNotEmpty() }
    onNodeWithText("Download").assertIsDisplayed()
    android.os.SystemClock.sleep(800)
    capture("grid-actions")
}

/** The app's own short waits follow the test's clock, which stands still in a plain sleep: no cover is asked for. */
internal fun ComposeTestRule.letAppRun(millis: Long) {
    val end = android.os.SystemClock.uptimeMillis() + millis
    waitUntil(millis + 5_000) { android.os.SystemClock.uptimeMillis() >= end }
}

internal fun ComposeTestRule.verifyBrowseFromSeries(card: SemanticsMatcher) {
    val backToSource = hasContentDescription("Back to source library")
    // The title owns the click. Avoid scrolling the root past its filters on compact screens.
    val title = hasText("Island Notes") and hasAnyAncestor(card)
    onNode(title, useUnmergedTree = true).performSemanticsAction(SemanticsActions.OnClick)
    waitUntil(15_000) { onAllNodes(backToSource).fetchSemanticsNodes().isNotEmpty() }
    val downloads = hasContentDescription("Downloads")
    if (onAllNodes(downloads).fetchSemanticsNodes().isEmpty()) {
        // On a phone a series has "Download 1" in that place, so the way back is its own.
        onNode(backToSource).performClick()
    } else {
        onNode(downloads).performClick()
        waitUntil(15_000) { onAllNodesWithText("Nothing in the queue").fetchSemanticsNodes().isNotEmpty() }
        onNodeWithText("Browse library").performScrollTo().performClick()
    }
    waitUntil(15_000) {
        onAllNodesWithText("Browse library").fetchSemanticsNodes().isEmpty() &&
            onAllNodes(backToSource).fetchSemanticsNodes().isEmpty() &&
            onAllNodes(card, useUnmergedTree = true).fetchSemanticsNodes().isNotEmpty()
    }
}

internal fun ComposeTestRule.verifyCompactSheets(card: SemanticsMatcher, capture: (String) -> Unit) {
    val filters = onNodeWithContentDescription("Filters").assert(panelButton("Open filters"))
    filters.assertIsDisplayed().assertWidthIsAtLeast(48.dp)
    filters.assertHasClickAction().assert(!hasText("Filters")) // TalkBack would read the label twice.
    val sort = onNodeWithContentDescription("Sort by Last read").assert(panelButton("Open sort and display"))
    check(filters.fetchSemanticsNode().boundsInRoot.right <= sort.fetchSemanticsNode().boundsInRoot.left)
    capture("library-filters")
    onNodeWithContentDescription("Downloads").performClick()
    waitUntil(15_000) { onAllNodesWithText("Nothing in the queue").fetchSemanticsNodes().isNotEmpty() }
    android.os.SystemClock.sleep(650)
    capture("clear")
    val browse = onNodeWithText("Browse library")
    browse.performScrollTo().assertIsDisplayed().assertIsEnabled()
    capture("clear-browse")
    browse.performClick()
    waitUntil(10_000) { onAllNodesWithText("Browse library").fetchSemanticsNodes().isEmpty() }
    val more = hasContentDescription("More actions") and hasAnyAncestor(card)
    val menu = onNode(more, useUnmergedTree = true)
    menu.performScrollTo().assertIsDisplayed()
    capture("library-menu")
    menu.performTouchInput { longClick() }
    waitUntil(15_000) { onAllNodesWithText("Book actions").fetchSemanticsNodes().isNotEmpty() }
    android.os.SystemClock.sleep(650)
    onNodeWithText("Book details").assertIsDisplayed()
    capture("quick")
    onNodeWithText("Select").performScrollTo().assertIsDisplayed().assertIsEnabled()
    capture("quick-select")
}

private fun panelButton(label: String) =
    SemanticsMatcher.expectValue(SemanticsProperties.Role, Role.Button) and SemanticsMatcher(label) {
        val click = it.config[SemanticsActions.OnClick]
        click.label == label && click.action != null
    }
