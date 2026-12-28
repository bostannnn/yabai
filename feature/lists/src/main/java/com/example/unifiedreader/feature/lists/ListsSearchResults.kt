package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.GridCells
import androidx.compose.foundation.lazy.grid.GridItemSpan
import androidx.compose.foundation.lazy.grid.LazyVerticalGrid
import androidx.compose.foundation.lazy.grid.items
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowWidth

/** Six tracks allow three lists and two books per line in the same scrolling viewport. */
@Composable
internal fun ListsSearchResults(
    content: ListsContent,
    found: ListsSearchResult,
    query: String,
    libraryName: String,
    onSearchLibrary: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val wide = currentAppWindowWidth() == AppWindowWidth.Expanded
    val gutter = appGutter()
    val empty = found.lists.isEmpty() && found.books.isEmpty()
    LazyVerticalGrid(
        columns = GridCells.Fixed(if (wide) 6 else 1),
        modifier = modifier,
        horizontalArrangement = Arrangement.spacedBy(AppLayout.inset),
        contentPadding = PaddingValues(gutter, AppLayout.contentTop, gutter, AppLayout.contentBottom),
    ) {
        if (found.lists.isNotEmpty()) {
            item(span = { GridItemSpan(maxLineSpan) }) { AppSectionHeading("Lists", count = appCount(found.lists.size)) }
            items(found.lists, key = { "list:${it.id}" }, span = { GridItemSpan(if (wide) 2 else 1) }) { list ->
                Column {
                    FoundListRow(content, list, query)
                    AppDivider()
                }
            }
        }
        if (found.books.isNotEmpty()) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                val gap = if (found.lists.isEmpty()) Dp.Hairline else AppLayout.gridGap
                AppSectionHeading("Books in your lists", Modifier.padding(top = gap), count = appCount(found.books.size))
            }
            items(found.books, key = { "book:${it.entry.itemId}" }, span = { GridItemSpan(if (wide) 3 else 1) }) { book ->
                Column {
                    FoundBookRow(book, query, content.itemsById, content.look.cover, onClick = { content.openBook(book) })
                    AppDivider()
                }
            }
        }
        if (empty) {
            item(span = { GridItemSpan(maxLineSpan) }) {
                Box(Modifier.fillMaxWidth().padding(top = AppLayout.sectionGap), contentAlignment = Alignment.Center) {
                    LoopEmptyMessage("No matches", "No list or book in a list matches “$query”.")
                }
            }
        }
        item(span = { GridItemSpan(maxLineSpan) }) {
            Box(Modifier.fillMaxWidth(), contentAlignment = if (empty) Alignment.Center else Alignment.CenterStart) {
                AppTextButton(onClick = onSearchLibrary) {
                    Text(searchLibraryLabel(libraryName, query), Modifier.weight(1f, fill = false), fontWeight = FontWeight.Bold)
                    Icon(AppIcons.ArrowForward, null, Modifier.padding(start = AppLayout.headingGap))
                }
            }
        }
    }
}

@Composable
private fun FoundListRow(content: ListsContent, list: UserList, query: String) {
    val progress = content.catalog.progressByItemId
    val place = list.server?.sourceType?.displayName() ?: "This device"
    val line = list.rowLine(progress).replaceFirstChar(Char::lowercaseChar)
    ListRow(
        list = list,
        line = "$place · $line",
        itemsById = content.itemsById,
        cover = content.look.cover,
        onClick = { content.actions.onOpenList(list) },
        onLongClick = { content.onMenu(list) },
        progress = list.readFraction(progress),
        pinned = content.catalog.preference(list).isPinned,
        highlight = query,
    )
}
