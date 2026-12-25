package com.example.unifiedreader.feature.downloads

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.ResolvedLibraryCover
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

@Composable
internal fun EmptyDownloads(
    books: List<ReadableItem>,
    context: DownloadRowContext,
    onOpen: (String, SourceType) -> Unit,
    onDismiss: () -> Unit,
    onBrowse: (() -> Unit)? = null,
) {
    var expanded by remember { mutableStateOf(false) }
    val colors = LocalLoopColors.current
    LazyColumn(
        Modifier.fillMaxWidth(),
        contentPadding = PaddingValues(AppLayout.inset, AppLayout.headingGap, AppLayout.inset, AppLayout.inset),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        item {
            Column(
                Modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
            ) {
                Row(Modifier.clearAndSetSemantics {}, horizontalArrangement = Arrangement.spacedBy((-10).dp)) {
                    if (books.isEmpty()) {
                        Icon(AppIcons.MenuBook, null, Modifier.size(72.dp), tint = colors.action)
                    }
                    books.take(3).forEach { OfflineCover(it, context) }
                }
                Text("Nothing in the queue", style = LoopType.title.copy(fontSize = 30.sp, lineHeight = 34.sp),
                    color = colors.onBackground, textAlign = TextAlign.Center)
                Text("Download a book from its details to read it offline.", color = colors.muted,
                    style = MaterialTheme.typography.bodyLarge, textAlign = TextAlign.Center)
                LoopPrimaryAction(if (onBrowse == null) "Done" else "Browse library", AppIcons.MenuBook,
                    onClick = onBrowse ?: onDismiss)
                if (books.isNotEmpty()) {
                    LoopSecondaryAction(
                        if (expanded) "Hide downloaded books" else "Show downloaded books",
                        onClick = { expanded = !expanded },
                    )
                }
            }
        }
        if (expanded) {
            items(books, key = ReadableItem::id) { book ->
                AppBookRow(
                    title = book.libraryPrimaryText(), titleStyle = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
                    cover = { OfflineCover(book, context) }, onClick = { onOpen(book.id, book.sourceType) },
                    supporting = { AppBookRowLine("Available offline", color = colors.positive) },
                ) { Icon(AppIcons.NavigateNext, null) }
            }
        }
    }
}

@Composable
private fun OfflineCover(book: ReadableItem, context: DownloadRowContext) {
    LaunchedEffect(book.id) { context.onCoverVisible(book, LibraryCoverImageVariant.ShelfRow) }
    ResolvedLibraryCover(
        item = book, coverImageUrlProvider = context.coverImageUrlProvider, imageVariant = LibraryCoverImageVariant.ShelfRow,
        showReadBadge = false, modifier = Modifier.size(56.dp, 84.dp),
    )
}
