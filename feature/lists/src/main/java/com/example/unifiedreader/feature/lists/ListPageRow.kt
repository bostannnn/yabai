package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.Composable

/** The app's tools above the books. The same selection lives in the phone's bar and the wide page's row. */
data class ListPageRow(
    val menu: @Composable () -> Unit = {},
    val selection: @Composable () -> Unit = {},
    val onSelectableBooks: (Set<String>) -> Unit = {},
)
