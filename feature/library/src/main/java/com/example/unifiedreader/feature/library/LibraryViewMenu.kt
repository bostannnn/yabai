package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import com.example.unifiedreader.core.model.LibraryFilterState
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.ui.components.AppSectionHeading
import com.example.unifiedreader.ui.components.LoopMenu
import com.example.unifiedreader.ui.components.LoopMenuChoice
import com.example.unifiedreader.ui.components.LoopMenuDivider

/** The heading over the covers. Where there are views to choose from, a tap opens them: "All books", "In progress"… */
@Composable
internal fun LibraryViewHeading(
    heading: LibraryGridHeading,
    onFilterStateChanged: (LibraryFilterState) -> Unit,
    modifier: Modifier = Modifier,
) {
    if (heading.choices.isEmpty()) {
        AppSectionHeading(text = heading.title, count = heading.count, prominent = true, modifier = modifier)
        return
    }
    var open by remember { mutableStateOf(false) }
    Box(modifier) {
        AppSectionHeading(
            text = heading.title, count = heading.count, prominent = true,
            onClick = { open = true }, onClickLabel = "Choose what shows",
            modifier = Modifier.testTag("library-view-heading"),
        )
        LoopMenu(expanded = open, onDismissRequest = { open = false }) {
            heading.choices.forEachIndexed { index, choice ->
                // The server's own libraries are another way to divide the same books.
                val before = heading.choices.getOrNull(index - 1)?.view
                if (choice.view is LibraryView.Library && before !is LibraryView.Library) LoopMenuDivider()
                LoopMenuChoice(
                    text = choice.title, count = choice.count, selected = choice.selected, enabled = choice.enabled,
                    onClick = {
                        open = false
                        if (!choice.selected) onFilterStateChanged(choice.filters)
                    },
                )
            }
        }
    }
}

/** What an empty grid says when only the heading's [view] leaves it empty; null for the filters' own words. */
internal fun emptyViewCopy(view: LibraryView): Pair<String, String>? = when (view) {
    LibraryView.All, is LibraryView.Library -> null
    LibraryView.InProgress -> "Nothing in progress" to "Open a book and read past its first page."
    LibraryView.OnHold -> "Nothing on hold" to "Books you put on hold will show here."
    LibraryView.Dropped -> "Nothing dropped" to "Books you drop will show here."
    LibraryView.NotStarted -> "You have started everything" to "New books will show here."
    LibraryView.OnThisDevice -> "Nothing on this device yet" to "Download a book to read it without a connection."
}
