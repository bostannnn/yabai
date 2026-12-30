package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.LibraryCoverAspectRatio
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppBookRowDefaults
import com.example.unifiedreader.ui.components.AppBookRowLine
import com.example.unifiedreader.ui.components.AppChip
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPlaceTab
import com.example.unifiedreader.ui.components.AppPlaceTabs
import com.example.unifiedreader.ui.components.AppListRow
import com.example.unifiedreader.ui.components.AppListRowDefaults
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSettingsRowDivider
import com.example.unifiedreader.ui.components.AppTabPill
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/** A list's cover: its first four books in its order, or the copy of each kept for a book that has left the library. */
@Composable
internal fun ListCoverOf(
    list: UserList,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    modifier: Modifier = Modifier,
) {
    val items = remember(list, itemsById) {
        list.sortedEntries().take(4).map { entry -> itemsById[entry.itemId] ?: entry.asReadableItem() }
    }
    ListJackets(count = items.size, modifier = modifier) { index, cellModifier -> cover(items[index], cellModifier) }
}

/** A list as an [AppListRow], its cover drawn from the library's covers. */
@Composable
internal fun ListRow(
    list: UserList,
    line: String,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
    progress: Float? = null,
    pinned: Boolean = false,
    selected: Boolean? = null,
    pressed: Boolean = false,
    highlight: String? = null,
) {
    AppListRow(
        name = list.name,
        line = line,
        cover = { coverModifier -> ListCoverOf(list, itemsById, cover, coverModifier) },
        onClick = onClick,
        onLongClick = onLongClick,
        onLongClickLabel = "More for this list",
        progress = progress,
        pinned = pinned,
        updatesItself = list.isBuiltFromRules,
        selected = selected,
        pressed = pressed,
        highlight = highlight,
        modifier = modifier,
    )
}

/**
 * A list's menu, from a long press on its folder or row: Pin to the top (or Unpin), Hide from
 * Lists (or Show again), Select several, and Edit, greyed with its reason for a list you can't change.
 */
@Composable
internal fun ListMenu(
    list: UserList,
    preference: ListPreference,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    onDismiss: () -> Unit,
    actions: ListsScreenActions,
) {
    val place = list.server?.sourceType?.displayName()
    val readOnly = when {
        list.kind.worksItselfOut -> "Works itself out from your reading"
        !list.isEditable -> "Someone else's: read-only"
        else -> null
    }
    LoopDetailSheet(onDismissRequest = onDismiss) {
        AppPanelHeader("List actions", onClose = { dismiss() })
        Column(Modifier.weight(1f, fill = false).verticalScroll(rememberScrollState())) {
            AppListRow(
                name = list.name, line = place ?: "This device", onClick = { onDismiss(); actions.onOpenList(list) },
                cover = { modifier -> ListCoverOf(list, itemsById, cover, modifier) },
            )
            AppSettingsRow(
                title = if (preference.isPinned) "Unpin" else "Pin to the top",
                supporting = if (preference.isPinned) null else "First on All and on ${place ?: "Your lists"}",
                icon = if (preference.isPinned) AppIcons.KeepOff else AppIcons.Keep,
                onClick = { onDismiss(); actions.onPin(listOf(list), !preference.isPinned) },
            )
            AppSettingsRow(
                title = if (preference.hidden) "Show again" else "Hide from Lists",
                supporting = if (preference.hidden) null else "Stays on ${place ?: "this device"}. Hidden brings it back.",
                icon = AppIcons.VisibilityOff,
                onClick = { onDismiss(); actions.onHide(listOf(list), !preference.hidden) },
            )
            AppSettingsRow(
                title = "Select several", icon = AppIcons.SelectAll,
                onClick = { onDismiss(); actions.onSelectionChange(setOf(list.id)) },
            )
            AppSettingsRow(
                title = "Edit", supporting = readOnly, enabled = readOnly == null,
                icon = AppIcons.Edit, onClick = { onDismiss(); actions.onEdit(list) },
            )
        }
    }
}

/** Sort stays within reach even when the places need to scroll sideways. */
@Composable
internal fun ListsToolRow(
    content: ListsContent,
    modifier: Modifier = Modifier,
) {
    val shown = content.shown
    val choice = shown.choice
    val page = shown.page
    val compact = currentAppWindowWidth() == AppWindowWidth.Compact || currentAppWindowHeight() == AppWindowHeight.Compact
    var sortOpen by remember(shown.place) { mutableStateOf(false) }
    val onChange: (ListsPlaceChoice) -> Unit = { content.actions.onPlaceChoiceChange(shown.place, it) }
    Column(modifier.fillMaxWidth()) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            AppPlaceTabs(
                content.catalog.places.map { (place, count) ->
                    AppPlaceTab(place.label(), place == shown.place, count) { content.actions.onFilterChange(place) }
                },
                Modifier.weight(1f),
            )
            val description = "Sort: ${choice.sort.label}"
            if (compact) {
                AppIconButton(onClick = { sortOpen = true }) { Icon(AppIcons.SwapVert, description) }
            } else {
                AppChip(
                    selected = false,
                    onClick = { sortOpen = true },
                    label = { Text(choice.sort.label) },
                    leadingIcon = { Icon(AppIcons.SwapVert, description, Modifier.size(AppListRowDefaults.markSize)) },
                )
            }
        }
        if (page != null && page.kinds.isNotEmpty()) {
            Row(
                modifier = Modifier.fillMaxWidth().horizontalScroll(rememberScrollState()),
                horizontalArrangement = Arrangement.spacedBy(ListTabGap),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                page.kinds.forEach { (kind, count) ->
                    AppTabPill(
                        label = kind.label,
                        selected = kind == choice.kind,
                        onClick = { onChange(choice.copy(kind = kind)) },
                        count = count.takeIf { kind != ListsKind.All || !compact },
                    )
                }
            }
        }
        if (sortOpen) {
            val sorts = page?.sorts ?: listOf(ListsSort.Name, ListsSort.Recent, ListsSort.Size)
            ListsPlaceOrderSheet(sorts, choice, onChange) { sortOpen = false }
        }
    }
}

/**
 * A place's end: the lists read through and the hidden ones, each a row that opens its lists in place, saying the first
 * few names. Shows only the ones that hold something.
 */
@Composable
internal fun ListsFolds(
    finished: List<UserList>,
    hidden: List<UserList>,
    openFold: ListsFold?,
    onToggle: (ListsFold) -> Unit,
    modifier: Modifier = Modifier,
) {
    AppPanel(modifier = modifier.fillMaxWidth()) {
        if (finished.isNotEmpty()) {
            AppSettingsRow(
                title = "Read through",
                supporting = "Every book read: " + namesLine(finished),
                icon = AppIcons.Check,
                value = finished.size.toString(),
                selected = openFold == ListsFold.Finished,
                onClick = { onToggle(ListsFold.Finished) },
            )
        }
        if (finished.isNotEmpty() && hidden.isNotEmpty()) AppSettingsRowDivider()
        if (hidden.isNotEmpty()) {
            AppSettingsRow(
                title = "Hidden",
                supporting = namesLine(hidden),
                icon = AppIcons.VisibilityOff,
                value = hidden.size.toString(),
                selected = openFold == ListsFold.Hidden,
                onClick = { onToggle(ListsFold.Hidden) },
            )
        }
    }
}

/** Which of a place's folds is open. */
enum class ListsFold { Finished, Hidden }

private fun namesLine(lists: List<UserList>): String {
    val names = lists.take(3).joinToString(", ") { it.name }
    return if (lists.size > 3) "$names and ${lists.size - 3} more" else names
}

/** A book a search found in your lists: its cover, title, author or series, and the lists holding it. */
@Composable
internal fun FoundBookRow(
    book: ListsFoundBook,
    query: String,
    itemsById: Map<String, ReadableItem>,
    cover: ListCover,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
) {
    val item = itemsById[book.entry.itemId] ?: book.entry.asReadableItem()
    val title = itemsById[book.entry.itemId]?.libraryBookTitle() ?: book.entry.title
    AppBookRow(
        title = title,
        highlight = query,
        titleStyle = LoopType.title.copy(fontSize = 22.sp, lineHeight = 26.sp),
        cover = { cover(item, Modifier.width(AppBookRowDefaults.largeCoverWidth).aspectRatio(2f / 3f)) },
        onClick = onClick,
        modifier = modifier,
        supporting = {
            book.byline(item, title)?.let { AppBookRowLine(text = it, highlight = query) }
            AppBookRowLine(text = book.whereLine(), maxLines = 2)
        },
        trailing = {
            Icon(imageVector = AppIcons.NavigateNext, contentDescription = null, tint = MaterialTheme.colorScheme.onSurfaceVariant)
        },
    )
}

/** The reading order under way: its next book, which goes on where you left it. The list itself is a folder below. */
@Composable
internal fun ListUnderWayRow(underWay: UserListUnderWay, cover: ListCover, onContinue: () -> Unit, modifier: Modifier = Modifier) {
    val item = underWay.next.item ?: underWay.next.entry.asReadableItem()
    val colors = LocalLoopColors.current
    AppPanel(onClick = onContinue, modifier = modifier.fillMaxWidth(), color = colors.raised, contentColor = colors.onBackground) {
        NextBookRow(
            action = "Continue · ${underWay.list.name}",
            title = item.libraryBookTitle(),
            line = "Book ${underWay.position} of ${underWay.count}",
            cover = { place -> cover(item, place) },
            ink = colors.onBackground, quietInk = colors.muted,
        )
    }
}

/** The one book to go on with: a small cover, what a tap does, its title, and an arrow. */
@Composable
internal fun NextBookRow(
    action: String,
    title: String,
    cover: @Composable (Modifier) -> Unit,
    ink: Color,
    quietInk: Color,
    modifier: Modifier = Modifier,
    line: String? = null,
) {
    Row(
        modifier.fillMaxWidth().padding(horizontal = AppLayout.gridGap, vertical = AppLayout.headingGap),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        cover(Modifier.width(NextCoverWidth).aspectRatio(LibraryCoverAspectRatio))
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(NextLineGap)) {
            Text(
                action, color = quietInk, fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold,
                maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            Text(
                title, color = ink, fontSize = 16.sp, lineHeight = 20.sp, fontWeight = FontWeight.Bold,
                maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            if (line != null) Text(line, color = quietInk, fontSize = 13.sp, lineHeight = 17.sp, maxLines = 1)
        }
        Icon(AppIcons.ArrowForward, null, tint = ink)
    }
}

private val ListTabGap: Dp = 4.dp
private val NextCoverWidth: Dp = 36.dp
private val NextLineGap: Dp = 2.dp
