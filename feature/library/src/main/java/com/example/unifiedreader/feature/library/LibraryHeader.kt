package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.LibrarySortMode
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.ReadableItemKind
import com.example.unifiedreader.core.model.bookCountLabel
import com.example.unifiedreader.core.model.volumeNumber
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

@Composable
fun isLibraryCompactWindow(): Boolean = currentAppWindowWidth() == AppWindowWidth.Compact

/** The two sort actions use the same menu and scroll reset as the catalog. Neither has a reverse direction. */
enum class LibrarySeriesOrder(val mode: LibrarySortMode) {
    UnreadFirst(LibrarySortMode.LAST_READ),
    Number(LibrarySortMode.SERIES),
}

enum class LibrarySeriesKind(val plural: String, val singular: String) {
    Issues("Issues", "issue"),
    Volumes("Volumes", "volume"),
    Books("Books", "book");

    internal fun countNoun(count: Int): String = when {
        this == Books -> bookCountLabel(count, formatNumber = null)
        count == 1 -> singular
        else -> plural.lowercase()
    }
}

fun librarySeriesKind(issues: List<ReadableItem>): LibrarySeriesKind = when {
    issues.firstOrNull()?.kind == ReadableItemKind.BOOK -> LibrarySeriesKind.Books
    issues.any { it.comicMetadata?.volumeNumber() != null } -> LibrarySeriesKind.Volumes
    else -> LibrarySeriesKind.Issues
}

/** What the page of a series offers beside its issues: reading the next one, and downloading what is left. */
class LibrarySeriesOffers(
    val read: LibrarySeriesRead? = null,
    val onRead: (ReadableItem) -> Unit = {},
    val downloads: LibrarySeriesDownloads? = null,
    val status: Pair<LibraryStatusScope, LibraryStatusActions>? = null,
)

/** [grid] is only for display. Selection and opening the reader still use the original items. */
class LibrarySeriesPage(
    val title: String,
    val kind: LibrarySeriesKind,
    val grid: List<ReadableItem>,
    val unreadFirst: Boolean = true,
    val loading: Boolean = false,
    private val offers: LibrarySeriesOffers = LibrarySeriesOffers(),
) {
    val read get() = offers.read
    val onRead get() = offers.onRead
    val downloads get() = offers.downloads
    internal val status get() = offers.status

    internal fun heading(counted: Boolean) = LibraryGridHeading(
        title = title,
        count = if (counted && !loading) formatCount(grid.size) else null,
    )

    internal fun sortOptions(): List<LibraryBrowseOption> = listOf(
        LibraryBrowseOption(LibrarySeriesOrder.UnreadFirst.mode.name, "Unread first", unreadFirst),
        LibraryBrowseOption(
            LibrarySeriesOrder.Number.mode.name,
            when (kind) {
                LibrarySeriesKind.Volumes -> "Volume order"
                LibrarySeriesKind.Issues -> "Issue order"
                LibrarySeriesKind.Books -> "Book order"
            },
            !unreadFirst,
        ),
    )
}

/** A long series name gives room to the count, which stays alongside the first line. */
@Composable
internal fun SeriesHeading(value: LibraryGridHeading, modifier: Modifier = Modifier) {
    Row(modifier.semantics(mergeDescendants = true) { heading() }) {
        Text(
            text = value.title,
            style = MaterialTheme.typography.titleLarge,
            color = LocalLoopColors.current.onBackground,
            fontWeight = FontWeight.ExtraBold,
            fontSize = if (isLibraryCompactWindow()) 22.sp else 26.sp,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
            modifier = Modifier.weight(1f, fill = false).alignByBaseline().padding(end = AppLayout.headingGap),
        )
        value.count?.let { count ->
            Text(
                text = count,
                style = MaterialTheme.typography.labelMedium.copy(fontSize = 15.sp, fontFeatureSettings = "tnum"),
                color = LocalLoopColors.current.muted,
                modifier = Modifier.alignByBaseline(),
            )
        }
    }
}
