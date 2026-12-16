@file:OptIn(ExperimentalLayoutApi::class)

package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryCoverAspectRatio
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import java.util.concurrent.TimeUnit

/** A list's own order determines both the mosaic and the next book, even when the grid is filtered. */
@Composable
internal fun UserListHeader(
    list: UserList,
    books: List<UserListBook>,
    next: UserListBook?,
    cover: ListCover,
    onOpenBook: (UserListBook) -> Unit,
    onEdit: () -> Unit,
    onAddBooks: (() -> Unit)?,
    modifier: Modifier = Modifier,
) {
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact
    val stack = LocalDensity.current.fontScale > 1.3f
    val colors = LocalLoopColors.current
    Column(modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        val mosaic = @Composable {
            val width = if (compact) UserListPageDefaults.mosaicWidthCompact else UserListPageDefaults.mosaicWidth
            Box(Modifier.width(width)) {
                ListJackets(count = books.size.coerceAtMost(4)) { index, cellModifier ->
                    val book = books[index]
                    cover(book.item ?: book.entry.asReadableItem(), cellModifier)
                }
            }
        }
        if (stack) {
            mosaic()
            ListTitle(list, books)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                mosaic()
                ListTitle(list, books, Modifier.weight(1f))
            }
        }
        val rules = list.smart?.rules
        if (rules != null) {
            FlowRow(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                rules.pills().forEach { pill ->
                    AppChip(selected = false, enabled = list.isEditable, onClick = onEdit, label = { Text(pill) })
                }
            }
        }
        if (next != null && list.kind != UserListKind.ServerCollection) {
            NextListBook(next, cover) { onOpenBook(next) }
        }
        if (list.kind == UserListKind.Stalled) {
            Text("Started, then left for ${TimeUnit.MILLISECONDS.toDays(StalledAfterMillis)} days.", color = colors.muted)
        } else if (list.kind == UserListKind.ServerMagicShelf && rules == null) {
            list.server?.let { Text("Change these rules in ${it.sourceType.displayName()}'s web app.", color = colors.muted) }
        }
        if (list.isEditable) ListActions(list, onEdit, onAddBooks)
    }
}

@Composable
private fun ListActions(list: UserList, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    if (list.smart != null) {
        AppTextButton(onClick = onEdit) {
            Icon(AppIcons.Tune, null)
            Text("Change filters", Modifier.padding(start = AppLayout.headingGap))
        }
    } else if (list.kind != UserListKind.ServerMagicShelf) {
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            if (onAddBooks != null) {
                AppTextButton(onClick = onAddBooks) {
                    Icon(AppIcons.Add, null)
                    Text("Add books", Modifier.padding(start = AppLayout.headingGap))
                }
            }
            AppTextButton(onClick = onEdit) {
                Icon(AppIcons.Edit, null)
                Text("Edit", Modifier.padding(start = AppLayout.headingGap))
            }
        }
    }
}

@Composable
private fun ListTitle(list: UserList, books: List<UserListBook>, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    Column(modifier, verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(list.headerCaption(books), color = colors.action, style = MaterialTheme.typography.labelMedium)
        Text(
            list.name, Modifier.semantics { heading() }, color = colors.onBackground,
            style = LoopType.title.copy(fontSize = 32.sp, lineHeight = 34.sp),
        )
        if (list.kind != UserListKind.Stalled) {
            list.description?.let { Text(it, color = colors.muted, style = MaterialTheme.typography.bodyMedium) }
        }
        Text(
            if (list.kind == UserListKind.ServerCollection) books.seriesSummaryLine() else books.summaryLine(),
            color = colors.onBackground, style = MaterialTheme.typography.bodyMedium,
        )
    }
}

@Composable
private fun NextListBook(book: UserListBook, cover: ListCover, open: () -> Unit) {
    val item = book.item ?: return
    val colors = LocalLoopColors.current
    val progress = book.progress?.takeIf { it.fraction > 0f }
    val action = if (progress != null) listOfNotNull("Continue", progress.pageLine()).joinToString(" · ") else "Read next"
    AppPanel(onClick = open, color = colors.raised, contentColor = colors.onBackground) {
        Row(
            Modifier.fillMaxWidth().padding(horizontal = AppLayout.gridGap, vertical = AppLayout.headingGap),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppBookRowDefaults.coverGap),
        ) {
            cover(item, Modifier.width(AppBookRowDefaults.coverWidth).aspectRatio(LibraryCoverAspectRatio))
            Column(Modifier.weight(1f)) {
                Text(action, color = colors.action, style = MaterialTheme.typography.labelMedium)
                Text(item.libraryBookTitle(), style = LoopType.synopsis, maxLines = 3, overflow = TextOverflow.Ellipsis)
            }
            Icon(
                AppIcons.ArrowForward, null, tint = colors.onAction,
                modifier = Modifier.size(AppBookRowDefaults.coverWidth)
                    .background(colors.action, CircleShape).padding(AppLayout.headingGap),
            )
        }
    }
}
