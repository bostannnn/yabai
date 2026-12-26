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
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.appTextButtonOnEdge
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.appActionWidth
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
    // A list you fill by hand and haven't yet: the header is the invitation, with the one thing to do.
    val invite = onAddBooks.takeIf { books.isEmpty() }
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
            ListTitle(list, books, invited = invite != null)
        } else {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                mosaic()
                Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap)) {
                    ListTitle(list, books, invited = invite != null)
                    if (!compact && invite != null) FirstBooksButton(invite)
                }
            }
        }
        if (invite != null) {
            if (compact || stack) FirstBooksButton(invite, Modifier.padding(top = AppLayout.headingGap))
            return@Column
        }
        ListRules(list, onEdit)
        if (next != null && list.kind != UserListKind.ServerCollection) {
            NextListBook(next, cover) { onOpenBook(next) }
        }
        list.howItFills()?.let { Text(it, color = LocalLoopColors.current.muted) }
        if (list.isEditable) ListActions(list, onEdit, onAddBooks)
    }
}

@Composable
private fun ListRules(list: UserList, onEdit: () -> Unit) {
    val rules = list.smart?.rules ?: return
    FlowRow(horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        rules.pills().forEach { pill ->
            AppChip(selected = false, enabled = list.isEditable, onClick = onEdit, label = { Text(pill) })
        }
    }
}

/** What puts books into a list you can't edit here; null for the ones you can. */
private fun UserList.howItFills(): String? = when {
    kind == UserListKind.Stalled -> "Started, then left for ${TimeUnit.MILLISECONDS.toDays(StalledAfterMillis)} days."
    kind == UserListKind.ServerMagicShelf && smart?.rules == null ->
        server?.let { "Change these rules in ${it.sourceType.displayName()}'s web app." }
    else -> null
}

@Composable
private fun FirstBooksButton(onAddBooks: () -> Unit, modifier: Modifier = Modifier) {
    val colors = LocalLoopColors.current
    AppButton(
        onClick = onAddBooks,
        modifier = modifier.appActionWidth(),
        colors = AppButtonDefaults.filledColors(containerColor = colors.action, contentColor = colors.onAction),
    ) {
        Icon(AppIcons.Add, null)
        Text("Add books", Modifier.padding(start = AppLayout.headingGap))
    }
}

@Composable
private fun ListActions(list: UserList, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    if (list.smart != null) {
        AppTextButton(onClick = onEdit, modifier = Modifier.appTextButtonOnEdge()) {
            Icon(AppIcons.Tune, null)
            Text("Change filters", Modifier.padding(start = AppLayout.headingGap))
        }
    } else if (list.kind != UserListKind.ServerMagicShelf) {
        FlowRow(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            if (onAddBooks != null) {
                AppTextButton(onClick = onAddBooks, modifier = Modifier.appTextButtonOnEdge()) {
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
private fun ListTitle(list: UserList, books: List<UserListBook>, invited: Boolean) {
    val colors = LocalLoopColors.current
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(list.headerCaption(books), color = colors.action, style = MaterialTheme.typography.labelMedium)
        Text(
            list.name, Modifier.semantics { heading() }, color = colors.onBackground,
            style = LoopType.title.copy(fontSize = 32.sp, lineHeight = 34.sp),
        )
        if (list.kind != UserListKind.Stalled) {
            list.description?.let { Text(it, color = colors.muted, style = MaterialTheme.typography.bodyMedium) }
        }
        // An empty list that fills itself says why below; it needs no "No books yet" here as well.
        val line = when {
            invited -> "No books yet. Pick titles from your library."
            books.isEmpty() -> null
            list.kind == UserListKind.ServerCollection -> books.seriesSummaryLine()
            list.kind == UserListKind.Finished -> books.finishedSummaryLine()
            else -> books.summaryLine()
        }
        if (line != null) Text(line, color = colors.onBackground, style = MaterialTheme.typography.bodyMedium)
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
                Text(
                    item.libraryBookTitle(), style = AppBookType.title(item.libraryBookTitle(), LoopType.synopsis),
                    maxLines = 3, overflow = TextOverflow.Ellipsis,
                )
            }
            Icon(
                AppIcons.ArrowForward, null, tint = colors.onAction,
                modifier = Modifier.size(AppBookRowDefaults.coverWidth)
                    .background(colors.action, CircleShape).padding(AppLayout.headingGap),
            )
        }
    }
}
