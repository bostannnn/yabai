package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Composable
import androidx.compose.runtime.key
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem

fun formatReaderFactory(
    vararg formats: FormatType,
    chrome: ReaderChrome,
    content: @Composable (
        item: ReadableItem,
        onBack: () -> Unit,
        navigationActions: ReaderNavigationActions,
    ) -> Unit,
): ReaderScreenFactory {
    val supportedFormats = formats.toSet()
    return object : ReaderScreenFactory {
        override fun supports(item: ReadableItem): Boolean = item.format in supportedFormats

        override val chrome: ReaderChrome = chrome

        @Composable
        override fun Content(
            item: ReadableItem,
            onBack: () -> Unit,
            navigationActions: ReaderNavigationActions,
        ) {
            // The host keeps one reader slot. Dispose the old book with its own save callbacks.
            key(item.id) { content(item, onBack, navigationActions) }
        }
    }
}
