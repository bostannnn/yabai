package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.performScrollToIndex
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class BookCoverTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    @Test
    fun composingAnEntireStripOnlyRequestsTheJacketInsideItsViewport() {
        val book = ReadableItem("first", SourceType.KAVITA, "books", title = "Orchard", format = FormatType.EPUB)
        val requests = mutableListOf<String>()
        val policy = BookCoverPolicy(
            lookup = { _, _ -> null },
            request = { item, _ -> requests += item.id },
        )
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy) {
                BoxWithConstraints {
                    val slot = Modifier.size(width = maxWidth, height = 100.dp)
                    Row(Modifier.horizontalScroll(rememberScrollState())) {
                        BookCover(book, slot)
                        repeat(10) { BookCover(book.copy(id = "later-$it"), slot) }
                    }
                }
            }
        }
        rule.runOnIdle { assertEquals(listOf(book.id), requests) }
    }

    @Test
    fun visibleMissRequestsOnceAndCachedJacketNeedsNoRequest() {
        val book = ReadableItem("cold", SourceType.KAVITA, "books", title = "Orchard", format = FormatType.EPUB)
        val requests = mutableListOf<String>()
        val policy = BookCoverPolicy(
            lookup = { item, _ -> "file:///cached".takeIf { item.id == "warm" } },
            request = { item, _ -> requests += item.id },
        )
        var generation by mutableLongStateOf(0L)
        var progress by mutableLongStateOf(0L)
        rule.setContent {
            CompositionLocalProvider(LocalBookCoverPolicy provides policy, LocalLibraryCoverGeneration provides generation) {
                LazyColumn(Modifier.height(300.dp).testTag("books")) {
                    items(5) { Spacer(Modifier.height(300.dp)) }
                    item { BookCover(book, Modifier.height(100.dp), isRead = progress > 0) }
                    item { BookCover(book.copy(id = "warm"), Modifier.height(100.dp).testTag("warm")) }
                }
            }
        }
        rule.runOnIdle { assertEquals(emptyList<String>(), requests) }
        rule.onNodeWithTag("books").performScrollToIndex(5)
        rule.onNodeWithTag("warm").assertIsDisplayed()
        rule.runOnIdle {
            assertEquals(listOf("cold"), requests)
            progress++
        }
        rule.runOnIdle {
            assertEquals(listOf("cold"), requests)
            generation++
        }
        rule.runOnIdle { assertEquals(listOf("cold", "cold"), requests) }
    }
}
