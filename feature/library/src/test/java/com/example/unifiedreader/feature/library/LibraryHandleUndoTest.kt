package com.example.unifiedreader.feature.library

import androidx.activity.ComponentActivity
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryView
import com.example.unifiedreader.core.model.withView
import com.example.unifiedreader.ui.components.AppNavigationRailDefaults
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppBackLayer
import com.example.unifiedreader.ui.components.LocalAppRailRoom
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.ui.components.rememberAppBackLayer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
class LibraryHandleUndoTest {
    @get:Rule
    val rule = createAndroidComposeRule<ComponentActivity>()

    private val source = SourceType.BOOKORBIT
    private val items = List(100) { ReadableItem("book-$it", source, "books", title = "Lantern $it", format = FormatType.EPUB) }
    private val entry = LibraryPileEntry(items.first(), ItemProgressSummary("Resume", 0.5f), lastReadAtEpochMillis = 1L)
    private val pile = LibraryPile(listOf(LibraryPileBook(entry)))
    private val all = LibraryFilterState()
    private val before = all.withView(LibraryView.OnHold, source).copy(tags = setOf("A", "B"), authors = setOf("C"))
    private val toasts = AppToastState()
    private var filters by mutableStateOf(before)
    private var query by mutableStateOf("  Lantern ")

    @Test
    @Config(qualifiers = "w400dp-h800dp")
    fun phoneNoticeRestoresViewPicksSearchAndScroll() = checkUndo(tablet = false)

    @Test
    @Config(qualifiers = "w1280dp-h800dp-land")
    fun tabletNoticeRestoresViewPicksSearchAndScroll() = checkUndo(tablet = true)

    @Test
    @Config(qualifiers = "w400dp-h800dp")
    fun reopeningLiveSearchWithdrawsTheShowAllHandleUntilCancel() {
        var live by mutableStateOf(false)
        val panel: LibrarySearchPage = { _ -> }
        lateinit var header: HeaderState
        rule.setContent {
            CompositionLocalProvider(LocalLibrarySearchPage provides if (live) panel else null) {
                ReadingHeaderHost {
                    header = checkNotNull(LocalHeader.current)
                    LibraryScreen(
                        selectedSource = source, browseContextKey = query, items = items, viewMode = LibraryViewMode.Grid,
                        catalogKind = LibraryCatalogKind.Books, pile = pile, searchQuery = query,
                        onClearSearch = { query = "" }, onItemSelected = {},
                    )
                    LibraryBrowseTopBarSearchField(query, { query = it }, onClick = {})
                }
            }
        }
        fun handle() = checkNotNull(header.listSheet).cover.handle
        rule.runOnIdle {
            assertNotNull(handle())
            live = true
        }
        rule.runOnIdle {
            assertNull(handle())
            live = false
        }
        rule.runOnIdle {
            assertEquals("  Lantern ", query)
            assertNotNull(handle())
        }
    }

    private fun checkUndo(tablet: Boolean) {
        var initial = LibraryScrollPosition(if (tablet) 61 else 62, 19)
        var shown = LibraryScrollPosition()
        lateinit var header: HeaderState
        rule.setContent {
            CompositionLocalProvider(
                LocalAppToastState provides toasts,
                LocalAppBackLayer provides if (tablet) rememberAppBackLayer() else null,
                LocalAppRailRoom provides if (tablet) AppNavigationRailDefaults.width else LocalAppRailRoom.current,
            ) {
                ReadingHeaderHost {
                    header = checkNotNull(LocalHeader.current)
                    LibraryScreen(
                        selectedSource = source, browseContextKey = "$filters $query", gridIdentityKey = source,
                        items = items, viewMode = LibraryViewMode.Grid, catalogKind = LibraryCatalogKind.Books,
                        pile = pile, pileBeside = tablet, filterState = filters, searchQuery = query,
                        onFilterStateChanged = { filters = it }, onClearFilters = { filters = all }, onClearSearch = { query = "" },
                        initialScrollPosition = initial, onScrollPositionChanged = { shown = it }, onItemSelected = {},
                    )
                    if (query.isNotBlank()) LibraryBrowseTopBarSearchField(query, { query = it }, onClick = {})
                    AppToastHost()
                }
            }
        }
        val saved = rule.runOnIdle {
            assertEquals(tablet, header.listSlide != null)
            assertTrue(shown.index > LibraryFoldListRow && shown.offset > 0)
            val place = shown
            initial = LibraryScrollPosition()
            val cover = checkNotNull(header.listSheet).cover
            val handle = checkNotNull(cover.handle)
            cover.pull(300f, 400f)
            assertTrue(cover.release(cancelled = false))
            handle.open(header.listSlide?.position)
            place
        }
        rule.runOnIdle {
            assertEquals(all, filters)
            assertEquals("", query)
            assertEquals(LibraryScrollPosition(), shown)
        }
        rule.onNodeWithText("Undo").performClick()
        rule.runOnIdle {
            assertEquals(LibraryView.OnHold, filters.libraryView(source))
            assertEquals(before, filters)
            assertEquals("  Lantern ", query)
            assertEquals(saved, shown)
            assertTrue(checkNotNull(header.listSheet).cover.covers)
        }
    }
}
