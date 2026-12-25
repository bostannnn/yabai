package com.example.unifiedreader.feature.library

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppLayout

/** At most six books. Keep partial rows aligned and each jacket and its caption a single action. */
@Composable
internal fun RecentSearchCovers(
    books: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
    localIds: Set<String>,
    coverUrl: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onOpen: (ReadableItem) -> Unit,
) {
    Column(
        Modifier.padding(horizontal = AppLayout.inset, vertical = AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        books.chunked(RecentColumns).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                row.forEach { book ->
                    Column(Modifier.weight(1f).clickable(role = Role.Button) { onOpen(book) }) {
                        val value = progress[book.id]
                        ResolvedLibraryCover(
                            book, coverUrl, isDownloaded = book.id in localIds, isRead = value?.isComplete == true,
                            modifier = Modifier.fillMaxWidth().aspectRatio(LibraryCoverAspectRatio),
                        )
                        Text(
                            itemPrimaryText(book), Modifier.padding(top = AppLayout.headingGap),
                            style = AppBookType.title(itemPrimaryText(book)).copy(fontSize = 16.sp, lineHeight = 18.sp),
                            maxLines = 2, overflow = TextOverflow.Ellipsis,
                        )
                        Text(
                            listOfNotNull(itemSecondaryText(book), value?.label).joinToString(" · "),
                            style = MaterialTheme.typography.bodySmall, color = MaterialTheme.colorScheme.onSurfaceVariant,
                            maxLines = 2, overflow = TextOverflow.Ellipsis,
                        )
                    }
                }
                repeat(RecentColumns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

private const val RecentColumns = 3
