package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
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
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextMotion
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.em
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.appActionWidth
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.coverSecondInk
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.util.concurrent.TimeUnit

/** The name of a list on its page. The folder's name is the same, only smaller, and grows into this one. */
internal val ListPageNameStyle = TextStyle(
    fontWeight = FontWeight.ExtraBold, fontSize = 32.sp, lineHeight = 1.12.em, letterSpacing = (-1.6).sp,
    textMotion = TextMotion.Animated,
)
internal const val ListPageNameLines = 3

/** Text on the colour of the list's first book, or on the quiet ground of an empty one. */
internal class ListPageInk(val first: Color, val second: Color, val onColour: Boolean)

@Composable
internal fun listPageInk(empty: Boolean): ListPageInk {
    val colors = LocalLoopColors.current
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

/** On the wide sheet the pile already offers the next book, and the command row has the name. */
@Composable
internal fun ListIntroduction(list: UserList, books: List<UserListBook>, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    val ink = listPageInk(empty = true)
    Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
        ListFacts(list, books, ink, invited = false)
        ListOptions(list, ink, onEdit, onAddBooks)
    }
}

@Composable
private fun ListOptions(list: UserList, ink: ListPageInk, onEdit: () -> Unit, onAddBooks: (() -> Unit)?) {
    ListRules(list, ink, onEdit)
    list.howItFills()?.let { Text(it, color = ink.second) }
    if (list.isEditable) ListActions(list, ink, onEdit, onAddBooks)
}

@Composable
private fun ListName(name: String, ink: ListPageInk, flight: ListFlight?) {
    Text(
        name,
        Modifier.semantics { heading() }.then(
            if (flight == null) Modifier else Modifier.onPlaced { flight.page.name = it }
                .graphicsLayer { alpha = if (flight.hidesName) 0f else 1f },
        ),
        color = ink.first, style = ListPageNameStyle, maxLines = ListPageNameLines, overflow = TextOverflow.Ellipsis,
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
        if (list.kind != UserListKind.Stalled) {
            list.description?.takeIf(String::isNotBlank)?.let {
                Text(it, color = ink.second, style = MaterialTheme.typography.bodyMedium)
            }
        }
        // An empty list that fills itself says why below; it needs no "No books yet" here as well.
        val line = when {
            invited -> "No books yet. Pick titles from your library."
            books.isEmpty() -> return@Column
            list.kind == UserListKind.ServerCollection -> books.seriesSummaryLine()
            list.kind == UserListKind.Finished -> books.finishedSummaryLine()
            else -> books.summaryLine()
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
private fun ListRules(list: UserList, ink: ListPageInk, onEdit: () -> Unit) {
    val rules = list.smart?.rules ?: return
    FlowRow(
        horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
    ) {
        rules.pills().forEach { pill ->
            Text(
                pill,
                Modifier.glass(ink, CircleShape).clickable(enabled = list.isEditable, onClickLabel = "Change filters", onClick = onEdit)
                    .padding(horizontal = AppLayout.gridGap, vertical = AppLayout.headingGap),
                color = ink.first, fontSize = 13.sp, lineHeight = 17.sp, fontWeight = FontWeight.SemiBold,
            )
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
private fun NextListBook(
    book: UserListBook,
    cover: ListCover,
    ink: ListPageInk,
    modifier: Modifier = Modifier,
    open: () -> Unit,
) {
    val item = book.item ?: return
    val progress = book.progress?.takeIf { it.fraction > 0f }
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
