package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.feature.library.readingStatus
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppListFolderDefaults
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.coverSecondInk
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopColors

/** How large a list's name is on its page; the folder's grows into it. */
internal const val ListPageNameSize = 32
internal const val ListPageNameLines = 3

/** Text on the colour of the list's first book, or on the quiet ground of an empty one. */
internal class ListPageInk(val first: Color, val second: Color, val onColour: Boolean)

@Composable
internal fun listPageInk(empty: Boolean): ListPageInk = listPageInk(empty, LocalLoopColors.current)

internal fun listPageInk(empty: Boolean, colors: LoopColors): ListPageInk {
    return if (empty) ListPageInk(colors.onBackground, colors.muted, onColour = false)
    else ListPageInk(colors.coverInk, colors.coverSecondInk, onColour = !colors.highContrast)
}

/**
 * The top of a list's page, on the list's own colour: its name, what it is, how much is in it, the book to go on with,
 * its rules, and what you can change. On a wide tablet the book stands beside the words.
 */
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
    val ink = listPageInk(empty = books.isEmpty())
    val flight = LocalListFlight.current
    // A list you fill by hand and haven't yet: the header is the invitation, with the one thing to do.
    val invite = onAddBooks.takeIf { books.isEmpty() }
    val upNext: (@Composable (Modifier) -> Unit)? = next?.takeIf { list.kind != UserListKind.ServerCollection }?.let { book ->
        { place -> NextListBook(book, cover, ink, place) { onOpenBook(book) } }
    }
    val beside = currentAppWindowWidth() == AppWindowWidth.Expanded && upNext != null
    Row(
        modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap), verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            ListName(list.name, ink, flight)
            Column(Modifier.comesWithPage(flight), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                ListFacts(list, books, ink, invited = invite != null)
                if (invite != null) {
                    FirstBooksButton(invite, Modifier.padding(top = AppLayout.headingGap))
                } else {
                    if (!beside) upNext?.invoke(Modifier.padding(top = AppLayout.headingGap).appActionWidth())
                    ListOptions(list, ink, onEdit, onAddBooks)
                }
            }
        }
        if (beside) upNext?.invoke(Modifier.comesWithPage(flight).width(AppLayout.actionMaxWidth))
    }
}

/** On the wide sheet the pile already offers the next book, and the row above has the name and the number of books. */
@Composable
internal fun ListIntroduction(list: UserList, books: List<UserListBook>, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    val ink = listPageInk(empty = true)
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Row(
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap),
        ) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(FactsGap)) {
                val more = list.countLine(books).split(FactsBetween).drop(1)
                Text(
                    (listOf(list.headerCaption(books)) + more).joinToString(FactsBetween), color = ink.second,
                    fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold,
                )
                ListDescription(list, ink)
            }
            if (list.isEditable) ListActions(list, ink, onEdit, onAddBooks)
        }
        ListRules(list, ink, onEdit)
        list.howItFills()?.let { Text(it, color = ink.second) }
    }
}

@Composable
private fun ListOptions(list: UserList, ink: ListPageInk, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        ListRules(list, ink, onEdit)
        list.howItFills()?.let { Text(it, color = ink.second) }
        if (list.isEditable) ListActions(list, ink, onEdit, onAddBooks, Modifier.padding(top = AppLayout.headingGap))
    }
}

@Composable
private fun ListName(name: String, ink: ListPageInk, flight: ListFlight?) {
    Text(
        name,
        Modifier.semantics { heading() }.then(
            if (flight == null) Modifier else Modifier.onPlaced { flight.page.name = it }
                .graphicsLayer { alpha = if (flight.hidesName) 0f else 1f },
        ),
        color = ink.first, style = AppListFolderDefaults.nameStyle(ListPageNameSize),
        maxLines = ListPageNameLines, overflow = TextOverflow.Ellipsis,
    )
}

/** What the folder doesn't bring comes in once the page has nearly opened. */
private fun Modifier.comesWithPage(flight: ListFlight?): Modifier = if (flight == null) this else graphicsLayer {
    alpha = if (flight.isFlying && flight.plan != null) restComes(flight.progress) else 1f
}

@Composable
private fun ListFacts(list: UserList, books: List<UserListBook>, ink: ListPageInk, invited: Boolean) {
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        Text(
            list.headerCaption(books), Modifier.padding(top = FactsGap), color = ink.second,
            fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold,
        )
        ListDescription(list, ink)
        // An empty list that fills itself says why below; it needs no "No books yet" here as well.
        val line = when {
            invited -> "No books yet. Pick titles from your library."
            books.isEmpty() -> return@Column
            else -> list.countLine(books)
        }
        val count = line.substringBefore(FactsBetween).takeIf { !invited }.orEmpty()
        Text(
            buildAnnotatedString {
                withStyle(SpanStyle(color = ink.first, fontWeight = FontWeight.ExtraBold)) { append(count) }
                append(line.removePrefix(count))
            },
            color = ink.second, fontSize = 15.sp, lineHeight = 20.sp, fontWeight = FontWeight.SemiBold,
        )
    }
}

@Composable
private fun ListDescription(list: UserList, ink: ListPageInk) {
    val text = list.description?.takeIf { it.isNotBlank() && list.kind != UserListKind.Stalled } ?: return
    Text(text, color = ink.second, style = MaterialTheme.typography.bodyMedium)
}

@Composable
private fun NextListBook(
    book: UserListBook,
    cover: ListCover,
    ink: ListPageInk,
    modifier: Modifier = Modifier,
    open: () -> Unit,
) {
    val item = book.item ?: return
    val progress = book.progress?.takeIf { it.readingStatus() == LibraryReadingStatus.IN_PROGRESS }
    NextBookRow(
        action = if (progress != null) listOfNotNull("Continue", progress.pageLine()).joinToString(FactsBetween) else "Read next",
        title = item.libraryBookTitle(),
        cover = { place -> cover(item, place) },
        ink = ink.first, quietInk = ink.second,
        modifier = modifier.glass(ink, RoundedCornerShape(LoopLayout.rowRadius)).clickable(role = Role.Button, onClick = open),
    )
}

private const val FactsBetween = " · "
private val FactsGap = 6.dp
