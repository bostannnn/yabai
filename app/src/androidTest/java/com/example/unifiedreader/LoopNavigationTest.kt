package com.example.unifiedreader

import android.graphics.Bitmap
import androidx.compose.runtime.mutableStateOf
import androidx.compose.ui.graphics.asAndroidBitmap
import androidx.compose.ui.test.SemanticsNodeInteraction
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.captureToImage
import androidx.compose.ui.test.hasContentDescription
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.isDialog
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.feature.lists.AddToListSheet
import com.example.unifiedreader.feature.lists.UserList
import com.example.unifiedreader.feature.lists.UserListKind
import com.example.unifiedreader.feature.lists.UserListOrder
import com.example.unifiedreader.feature.lists.toUserListEntry
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assume.assumeTrue
import org.junit.Rule
import org.junit.Test

class LoopNavigationTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun membershipReflectsPublishedStateAfterReopening() {
        val item = ReadableItem(id = "test", sourceType = SourceType.LOCAL, libraryId = "test", title = "A book", format = FormatType.PDF)
        val list = mutableStateOf(UserList("test", "Weekend", null, UserListKind.User, UserListOrder.Custom, false, 0, 0, 0, emptyList()))
        val visible = mutableStateOf(true)
        val changes = mutableListOf<Boolean>()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                if (visible.value) {
                    AddToListSheet(
                        items = listOf(item), lists = listOf(list.value),
                        onSetInList = { current, checked ->
                            changes.add(checked)
                            list.value = current.copy(entries = if (checked) listOf(item.toUserListEntry(0, 0)) else emptyList())
                        },
                        onNewList = {}, onDismiss = { visible.value = false },
                    )
                }
            }
        }
        rule.onNodeWithText("Weekend").performClick()
        rule.onNodeWithText("Number 1 of 1", substring = true).assertExists()
        rule.onNode(isDialog()).captureLoop("membership")
        rule.onNodeWithText("Done").performClick()
        rule.waitUntil(5_000) { !visible.value }
        rule.runOnIdle { visible.value = true }
        rule.onNodeWithText("Weekend").assertIsOn().performClick()
        rule.runOnIdle { assertEquals(listOf(true, false), changes) }
    }

    @Test
    fun phoneTabsAndSearch() {
        val config = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration
        assumeTrue(config.screenWidthDp < 600 && config.screenHeightDp >= 480)
        val destination = mutableStateOf(TopLevelDestination.Library)
        var searched = false
        var listsSearched = false
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                LibraryDock(destination.value, { destination.value = it }, { searched = true }, true, null, { listsSearched = true })
            }
        }
        rule.onRoot().captureLoop("dock")
        for (tab in listOf("Journal", "Settings", "Lists", "Library")) {
            rule.onNode(hasText(tab) or hasContentDescription(tab)).performClick().assertIsSelected()
            rule.onNode(hasText("Search") or hasContentDescription("Search")).performClick()
            rule.runOnIdle {
                val lists = tab == "Lists"
                assertEquals(lists, listsSearched)
                assertEquals(!lists, searched)
                assertEquals(if (lists) TopLevelDestination.Lists else TopLevelDestination.Library, destination.value)
                searched = false
                listsSearched = false
            }
        }
    }
}

internal fun SemanticsNodeInteraction.captureLoop(name: String) {
    if (InstrumentationRegistry.getArguments().getString("capture") != "true") return
    val image = try {
        captureToImage()
    } catch (_: androidx.compose.ui.test.ComposeTimeoutException) {
        // A busy software renderer can miss the first PixelCopy frame.
        captureToImage()
    }.asAndroidBitmap()
    val cache = InstrumentationRegistry.getInstrumentation().targetContext.cacheDir
    File(cache, "$name.png").outputStream().use { image.compress(Bitmap.CompressFormat.PNG, 100, it) }
}
