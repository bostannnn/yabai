package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButton
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Tap for details. Holding the inline button exposes actions without changing long-press selection on the cover. */
@Composable
fun LibraryItemPageButton(
    item: ReadableItem,
    actionContext: LibraryItemActionContext,
    modifier: Modifier = Modifier,
    onRead: (() -> Unit)? = null,
    onSelect: (() -> Unit)? = null,
) {
    var showActions by remember(item.id) { mutableStateOf(false) }
    val details = rememberBookDetails(LocalBookJacket.current) { actionContext.onOpenItemPage(item) }
    LibraryItemMenuButton(
        onClick = details,
        onLongClick = if (onRead != null) ({ showActions = true }) else null,
        modifier = modifier,
    )
    if (showActions && onRead != null) {
        LoopDetailSheet(
            onDismissRequest = { showActions = false },
            options = AppSheetOptions(width = AppSideSheetDefaults.optionsWidth, containerColor = LocalLoopColors.current.background),
        ) {
            AppPanelHeader("Book actions", prominent = true, onClose = { dismiss() })
            Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
                AppBookRow(
                    title = itemPrimaryText(item),
                    titleStyle = AppBookType.title(itemPrimaryText(item)).copy(fontSize = 28.sp, lineHeight = 30.sp),
                    contentPadding = PaddingValues(
                        start = AppLayout.inset, end = AppLayout.inset,
                        top = LoopLayout.bookActionTopInset, bottom = AppLayout.inset,
                    ),
                    cover = {
                        BookCover(
                            item, showReadBadge = false,
                            modifier = Modifier.width(64.dp).aspectRatio(2f / 3f),
                        )
                    },
                    supporting = {
                        val progress = actionContext.progressByItemId[item.id]
                        val byline = itemSecondaryText(item) ?: item.format.name
                        if (item.isSeriesContainer) AppBookRowLine(byline) else StatusByline(
                            byline, progress, status = actionContext.readingStatusByItemId[item.id] ?: progress.readingStatus(),
                        )
                    },
                )
                val close = { showActions = false }
                BookActionRow(BookPageAction("Book details", LoopIcons.PageY, onClick = details), close)
                val read = if (item.isSeriesContainer) item.showSeriesLabel else "Read"
                BookActionRow(BookPageAction(read, LoopIcons.Book, onClick = onRead), close)
                ItemStatusRow(item, actionContext, inMenu = true, onChosen = close)
                bookPageActions(item, actionContext).forEach { BookActionRow(it, close) }
                onSelect?.let { BookActionRow(BookPageAction("Select", LoopIcons.Finish, onClick = it), close) }
            }
        }
    }
}

@Composable
private fun BookActionRow(action: BookPageAction, close: () -> Unit) {
    Column {
        AppSheetDivider()
        AppSettingsRow(
            title = action.label,
            modifier = Modifier.padding(horizontal = AppLayout.headingGap),
            icon = action.icon,
            enabled = action.enabled,
            onClick = { close(); action.onClick() },
        )
    }
}
