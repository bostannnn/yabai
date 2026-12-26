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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * At most six books: two rows of three on a phone, one row where there is room, so the keyboard covers none of them.
 * Partial rows stay aligned, and each jacket and its caption are one action.
 */
@Composable
internal fun RecentSearchCovers(
    books: List<ReadableItem>,
    progress: Map<String, ItemProgressSummary>,
    localIds: Set<String>,
    coverUrl: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpen: (ReadableItem) -> Unit,
) {
    val columns = if (currentAppWindowWidth() == AppWindowWidth.Compact) PhoneColumns else WideColumns
    Column(
        Modifier.padding(horizontal = AppLayout.inset).padding(bottom = AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        books.chunked(columns).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(CoverGap)) {
                row.forEach { book ->
                    RecentSearchCover(
                        book, progress[book.id], book.id in localIds, coverUrl, onCoverVisible,
                        onOpen = { onOpen(book) }, modifier = Modifier.weight(1f),
                    )
                }
                repeat(columns - row.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun RecentSearchCover(
    book: ReadableItem,
    progress: ItemProgressSummary?,
    isDownloaded: Boolean,
    coverUrl: (ReadableItem, LibraryCoverImageVariant) -> String?,
    onCoverVisible: (ReadableItem, LibraryCoverImageVariant) -> Unit,
    onOpen: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Column(modifier.clickable(role = Role.Button, onClick = onOpen)) {
        VisibleResolvedLibraryCover(
            book, coverUrl, onCoverVisible, isDownloaded = isDownloaded, isRead = progress?.isComplete == true,
            modifier = Modifier.fillMaxWidth().aspectRatio(LibraryCoverAspectRatio),
        )
        Text(
            itemPrimaryText(book), Modifier.padding(top = AppLayout.headingGap), color = colors.onBackground,
            style = MaterialTheme.typography.labelLarge.copy(fontSize = 14.sp, lineHeight = 17.sp, letterSpacing = (-0.3).sp),
            fontWeight = FontWeight.Bold, maxLines = 2, overflow = TextOverflow.Ellipsis,
        )
        itemSecondaryText(book)?.let { RecentLine(it) }
        librarySearchReadState(progress)?.let { RecentLine(it) }
    }
}

@Composable
private fun RecentLine(text: String) {
    Text(
        text, color = LocalLoopColors.current.muted, maxLines = 1, overflow = TextOverflow.Ellipsis,
        style = MaterialTheme.typography.labelMedium.copy(fontSize = 13.sp, lineHeight = 17.sp),
    )
}

private const val PhoneColumns = 3
private const val WideColumns = 6
private val CoverGap = 12.dp
