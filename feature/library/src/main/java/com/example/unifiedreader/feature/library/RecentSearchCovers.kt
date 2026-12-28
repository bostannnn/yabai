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
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * Two rows of three on a phone, one row of up to seven on a tablet.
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
    // One row on a tablet: six upright, seven on its side, so the line under a cover ends above the keyboard.
    val columns = when (currentAppWindowWidth()) {
        AppWindowWidth.Compact -> PhoneColumns
        AppWindowWidth.Expanded -> TabletRecentLimit
        else -> PhoneRecentLimit
    }
    Column(
        Modifier.padding(horizontal = appGutter()).padding(bottom = AppLayout.gridGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        books.chunked(columns).forEach { row ->
            val gap = if (columns == PhoneColumns) CoverGap else AppLayout.gridGap
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(gap)) {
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
            style = AppBookType.title(itemPrimaryText(book)).copy(fontSize = 17.sp, lineHeight = 20.sp),
            fontWeight = FontWeight.SemiBold, maxLines = 1, overflow = TextOverflow.Ellipsis,
        )
        progress?.let { RecentLine("${it.percentLabel} read") }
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
private val CoverGap = 12.dp
