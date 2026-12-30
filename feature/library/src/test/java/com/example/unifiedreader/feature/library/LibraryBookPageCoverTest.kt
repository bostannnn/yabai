package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class LibraryBookPageCoverTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun `a related row requests its missing cover only when scrolled into view`() {
        val book = ReadableItem("related", SourceType.KAVITA, "books", title = "The Orchard", format = FormatType.EPUB)
        val requests = mutableListOf<Pair<String, LibraryCoverImageVariant>>()
        val policy = BookCoverPolicy(
            lookup = { _, _ -> null },
            request = { item, variant -> requests.add(item.id to variant) },
        )
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy) {
                MaterialTheme {
                    LazyColumn(Modifier.height(300.dp).testTag("page")) {
                        items(5) { Spacer(Modifier.height(300.dp)) }
                        item {
                            LibraryBookPageRow(
                                title = "Similar titles",
                                books = listOf(book),
                                onShowBook = {},
                            )
                        }
                    }
                }
            }
        }
        rule.runOnIdle { assertTrue(requests.isEmpty()) }
        rule.onNodeWithTag("page").performScrollToIndex(5)
        rule.onNodeWithText("Similar titles").assertIsDisplayed()
        rule.runOnIdle { assertEquals(listOf(book.id to LibraryCoverImageVariant.Grid), requests) }
    }
}
