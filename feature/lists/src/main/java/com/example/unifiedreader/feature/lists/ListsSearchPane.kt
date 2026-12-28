package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.BoxWithConstraintsScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.consumeWindowInsets
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.ime
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.grid.LazyGridState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clipToBounds
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.focus.onFocusChanged
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.nestedscroll.NestedScrollConnection
import androidx.compose.ui.input.nestedscroll.NestedScrollSource
import androidx.compose.ui.input.nestedscroll.nestedScroll
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.platform.LocalSoftwareKeyboardController
import androidx.compose.ui.text.font.FontWeight
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LocalAppScreenLeaving
import com.example.unifiedreader.ui.components.appGutter
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ensureActive
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.withContext

@Composable
internal fun ListsSearchPane(
    state: ListsRouteState,
    content: ListsContent,
    libraryName: String,
    onSearchLibrary: (String) -> Unit,
    modifier: Modifier = Modifier,
    drawer: @Composable BoxWithConstraintsScope.(LazyGridState) -> Unit,
) {
    val query = state.searchQuery.trim()
    val found = rememberResults(content, query)
    val focus = LocalFocusManager.current
    val tools = rememberSaveableStateHolder()
    var submitted by remember { mutableStateOf<String?>(null) }
    val latestContent by rememberUpdatedState(content)
    val leaving = LocalAppScreenLeaving.current
    LaunchedEffect(submitted, query, found, leaving) {
        if (leaving || submitted != state.searchQuery.trim() || !state.isSearchHeader) {
            submitted = null
        } else if (submitted == query && found != null) {
            submitted = null
            latestContent.openFirst(found)
        }
    }
    val grid = remember(state, state.isSearching) {
        val saved = state.gridState
        if (state.isSearching) LazyGridState(saved.firstVisibleItemIndex, saved.firstVisibleItemScrollOffset) else saved
    }
    Column(modifier) {
        ListsSearchField(state, onSearch = {
            submitted = state.searchQuery.trim().takeIf(String::isNotEmpty)
            focus.clearFocus()
        })
        if (!state.isSearching) {
            tools.SaveableStateProvider("places") { ListsToolRow(content, Modifier.padding(horizontal = appGutter())) }
        }
        val viewport = Modifier.weight(1f).fillMaxWidth().clipToBounds()
        val search = if (state.isSearching) {
            val foot = PaddingValues(bottom = content.look.bottomInset)
            Modifier.padding(foot).consumeWindowInsets(foot).imePadding().dismissKeyboardOnDrag()
        } else {
            Modifier
        }
        BoxWithConstraints(viewport.then(search)) {
            if (query.isEmpty()) {
                drawer(this, grid)
            } else if (found != null) {
                key(query) {
                    ListsSearchResults(content, found, query, libraryName, onSearchLibrary = { onSearchLibrary(query) })
                }
            }
        }
    }
}

@Composable
private fun rememberResults(content: ListsContent, query: String): ListsSearchResult? {
    val catalog = content.catalog
    val items = content.itemsById
    var found by remember(query, catalog, items) { mutableStateOf<ListsSearchResult?>(null) }
    LaunchedEffect(query, catalog, items) {
        if (query.isNotEmpty()) {
            found = withContext(Dispatchers.Default) { catalog.search(query, items) { ensureActive() } }
        }
    }
    return found
}

private fun ListsContent.openFirst(found: ListsSearchResult) {
    val list = found.lists.firstOrNull()
    val book = found.books.firstOrNull()
    when {
        list != null -> actions.onOpenList(list)
        book != null -> openBook(book)
    }
}

internal fun ListsContent.openBook(book: ListsFoundBook) {
    actions.onOpenBook(itemsById[book.entry.itemId] ?: book.entry.asReadableItem())
}

@Composable
private fun ListsSearchField(state: ListsRouteState, onSearch: () -> Unit) {
    val focus = LocalFocusManager.current
    val keyboard = LocalSoftwareKeyboardController.current
    var focused by remember { mutableStateOf(false) }
    val requester = remember { FocusRequester() }
    val requested = state.shouldFocusSearch
    val ime = WindowInsets.ime
    val density = LocalDensity.current
    // Android may consume Back in the IME. A drag or a submission clears focus before hiding it.
    LaunchedEffect(state, focused, ime, density) {
        if (focused) {
            val visible = snapshotFlow { ime.getBottom(density) > 0 }
            visible.first { it }
            visible.first { !it }
            if (focused && state.isSearchHeader) state.endSearch()
        }
    }
    LaunchedEffect(state.isSearching, requested) {
        if (requested) {
            state.isSearchRequested = false
            keyboard?.show()
        } else if (!state.isSearching && focused) {
            focus.clearFocus()
        }
    }
    Row(Modifier.fillMaxWidth().padding(horizontal = appGutter()), verticalAlignment = Alignment.CenterVertically) {
        AppSearchField(
            query = state.searchQuery,
            onQueryChange = {
                state.isSearching = true
                state.searchQuery = it
                if (it.isEmpty()) {
                    requester.requestFocus()
                    keyboard?.show()
                }
            },
            placeholder = "Search lists and books",
            autoFocus = requested,
            onSearch = onSearch,
            modifier = Modifier.weight(1f).focusRequester(requester).onFocusChanged {
                focused = it.isFocused
                if (focused) state.isSearching = true
            },
        )
        if (state.isSearching) {
            AppTextButton(onClick = { focus.clearFocus(); state.endSearch() }) {
                Text("Cancel", fontWeight = FontWeight.Bold)
            }
        }
    }
}

@Composable
private fun Modifier.dismissKeyboardOnDrag(): Modifier {
    val focus = LocalFocusManager.current
    val connection = remember(focus) {
        object : NestedScrollConnection {
            override fun onPreScroll(available: Offset, source: NestedScrollSource): Offset {
                if (source == NestedScrollSource.UserInput && available.y != 0f) focus.clearFocus()
                return Offset.Zero
            }
        }
    }
    return nestedScroll(connection)
}
