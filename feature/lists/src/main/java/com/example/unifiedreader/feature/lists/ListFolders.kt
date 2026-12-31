package com.example.unifiedreader.feature.lists

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.bookCountLabel as modelBookCountLabel
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.feature.library.ItemProgressSummary
import com.example.unifiedreader.ui.components.AppFolderPlaces
import com.example.unifiedreader.ui.components.AppListFolder
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppListFolderMark
import com.example.unifiedreader.ui.components.AppListFolderSize
import com.example.unifiedreader.ui.components.AppListFolderWords
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.appCount
import com.example.unifiedreader.ui.components.loopCoverTones

/** The deep colour of a book's cover, as behind the book on the library's pile. */
typealias ListTones = @Composable (item: ReadableItem) -> LoopCoverTones

/** What a folder is made of: small covers and a cover's colour. Without the library both have a plain stand-in. */
class ListFolderArt(val cover: ListCover, val tones: ListTones = { loopCoverTones(null) })

/** One list in the drawer. Its covers and its colour are only asked for while it is near the screen. */
@Composable
internal fun ListFolder(
    list: UserList,
    line: String,
    pinned: Boolean,
    itemsById: Map<String, ReadableItem>,
    art: ListFolderArt,
    size: AppListFolderSize,
    flight: ListFlight?,
    spot: ListFolderSpot,
    onClick: () -> Unit,
    onLongClick: () -> Unit,
    modifier: Modifier = Modifier,
    dim: () -> Float = { 0f },
    visible: () -> Boolean = { true },
) {
    val books = remember(list, itemsById) { list.folderBooks(itemsById) }
    val places = remember(list.id) { AppFolderPlaces() }
    if (flight != null) {
        val inDrawer = rememberUpdatedState(visible)
        DisposableEffect(flight, spot, places, books) {
            places.shown = { flight.folderShows(spot) }
            onDispose(flight.folders.add(spot, places, books.map { it.id }) { inDrawer.value() })
        }
    }
    AppListFolder(
        words = remember(list, line, pinned) { AppListFolderWords(list.name, line, list.folderMarks(pinned)) },
        tones = books.firstOrNull()?.let { art.tones(it) },
        covers = books.size,
        onClick = onClick,
        onLongClick = onLongClick,
        onLongClickLabel = "More for this list",
        modifier = modifier,
        size = size,
        places = places,
        dim = dim,
    ) { index, place -> art.cover(books[index], place) }
}

private fun UserList.folderMarks(pinned: Boolean) = buildList {
    if (pinned) add(AppListFolderMark.Pinned)
    if (isBuiltFromRules) add(AppListFolderMark.UpdatesItself)
}

/** The books whose covers look out of the folder: the first three in the list's order. */
internal fun UserList.folderBooks(itemsById: Map<String, ReadableItem>): List<ReadableItem> =
    sortedEntries().take(AppListFolderDefaults.Covers).map { entry -> itemsById[entry.itemId] ?: entry.asReadableItem() }

/** A series isn't a book, so a list with one in it counts titles: "5 books", "13 titles". */
internal fun UserList.countLabel(count: Int = entries.size): String {
    if (entries.none { it.asReadableItem().isSeriesContainer() }) return modelBookCountLabel(count, ::appCount)
    return if (count == 1) "1 title" else "${appCount(count)} titles"
}

internal val UserList.folderCount: Int?
    get() = server?.memberCount ?: entries.size.takeIf { server == null || it > 0 }

internal val UserList.isEmptyFolder: Boolean get() = folderCount == 0

/**
 * A folder's line: how much is in it, or how far you are, then where it lives ([withPlace], where lists of every
 * place lie together) or what kind of list it is. "5 books · Your lists", "9 of 22 read · Kavita", "Empty · Your lists".
 */
internal fun UserList.folderLine(progressByItemId: Map<String, ItemProgressSummary>, withPlace: Boolean): String {
    val count = folderCount
    val read = if (isReadingOrder) entries.count { entry -> progressByItemId[entry.itemId]?.isFinished == true } else 0
    val holds = when {
        count == null -> null
        count == 0 -> "Empty"
        read > 0 -> "${appCount(read)} of ${appCount(count)} read"
        kind == UserListKind.ServerCollection -> "${appCount(count)} series"
        kind == UserListKind.ServerReadingList -> if (count == 1) "1 issue" else "${appCount(count)} issues"
        else -> countLabel(count)
    }
    val about = when {
        kind.worksItselfOut -> "Fills itself"
        withPlace -> server?.sourceType?.displayName() ?: ListsFilter.Yours.label()
        else -> kindLabel()
    }
    return listOfNotNull(holds, about).joinToString(" · ")
}

internal fun UserList.serverLineWithoutBooks(withKind: Boolean): String =
    listOfNotNull(kindLabel().takeIf { withKind }, "Empty".takeIf { isEmptyFolder }, yearsLabel()).joinToString(" · ")

private fun UserList.kindLabel(): String? = when (kind) {
    UserListKind.Smart -> "Smart list"
    UserListKind.ServerReadingList -> "Reading list"
    UserListKind.ServerCollection -> "Collection"
    UserListKind.ServerMagicShelf -> "Magic shelf"
    UserListKind.ServerShelf -> "Shelf"
    else -> null
}
