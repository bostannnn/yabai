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
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButtonStyle
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppSheetOptions
import com.example.unifiedreader.ui.components.AppSideSheetDefaults
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSheetDivider
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.theme.LoopType
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Tap for details. Holding the inline button exposes actions without changing long-press selection on the cover. */
@Composable
fun LibraryItemPageButton(
    item: ReadableItem,
    actionContext: LibraryItemActionContext,
    modifier: Modifier = Modifier,
    buttonStyle: LibraryItemMenuButtonStyle = LibraryItemMenuButtonStyle.CompactOverlay,
    coverImageUrlProvider: (ReadableItem, LibraryCoverImageVariant) -> String? = { book, _ -> book.coverUrl },
    onRead: (() -> Unit)? = null,
    onSelect: (() -> Unit)? = null,
) {
    var showActions by remember(item.id) { mutableStateOf(false) }
    val details = rememberBookDetails(LocalBookJacket.current) { actionContext.onOpenItemPage(item) }
    LibraryItemMenuButton(
        onClick = details,
        onInlineLongClick = if (onRead != null) ({ showActions = true }) else null,
        modifier = modifier,
        style = buttonStyle,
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
                    titleStyle = LoopType.title.copy(fontSize = 28.sp, lineHeight = 30.sp, letterSpacing = (-0.7).sp),
                    contentPadding = PaddingValues(
                        start = AppLayout.inset, end = AppLayout.inset,
                        top = LoopLayout.bookActionTopInset, bottom = AppLayout.inset,
                    ),
                    cover = {
                        ResolvedLibraryCover(
                            item, coverImageUrlProvider, showReadBadge = false,
                            modifier = Modifier.width(64.dp).aspectRatio(2f / 3f),
                        )
                    },
                    supporting = {
                        val progress = actionContext.progressByItemId[item.id]
                        val status = when {
                            item.isSeriesContainer -> null
                            progress?.isComplete == true -> "Finished"
                            progress?.hasStarted == true -> progress.percentLabel
                            else -> "Unread"
                        }
                        AppBookRowLine(listOfNotNull(itemSecondaryText(item) ?: item.format.name, status).joinToString(" · "))
                    },
                )
                val actions = listOf(
                    BookPageAction("Book details", LoopIcons.PageY, onClick = details),
                    BookPageAction(if (item.isSeriesContainer) "Show issues" else "Read", LoopIcons.Book, onClick = onRead),
                ) + bookPageActions(item, actionContext.progressByItemId[item.id], actionContext) +
                    listOfNotNull(onSelect?.let { BookPageAction("Select", LoopIcons.Finish, onClick = it) })
                actions.forEach { action ->
                    AppSheetDivider()
                    AppSettingsRow(
                        title = action.label,
                        modifier = Modifier.padding(horizontal = AppLayout.headingGap),
                        icon = action.icon,
                        enabled = action.enabled,
                        onClick = { showActions = false; action.onClick() },
                    )
                }
            }
        }
    }
}
