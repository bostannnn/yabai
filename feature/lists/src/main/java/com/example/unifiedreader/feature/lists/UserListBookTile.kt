package com.example.unifiedreader.feature.lists

import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.isSeriesContainer
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.seriesCountLabel
import com.example.unifiedreader.feature.library.LibraryRatingBadgeState
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.feature.library.mark
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppRoundCheck
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * A book in a list as a cover, like the library's: its number on the cover in Your order, a check
 * when finished, the title and one line under it. Picking shows a round check on the cover. Where
 * [everyBookIsRead] (Finished) nothing is faded or checked, and the line starts with your stars.
 */
@OptIn(ExperimentalFoundationApi::class)
@Composable
internal fun UserListBookTile(
    book: UserListBook,
    number: Int?,
    isNext: Boolean,
    showSource: Boolean,
    cover: ListCover,
    selected: Boolean?,
    onClick: () -> Unit,
    onLongClick: (() -> Unit)?,
    modifier: Modifier = Modifier,
    coverModifier: Modifier = Modifier,
    everyBookIsRead: Boolean = false,
    rating: LibraryRatingBadgeState? = null,
) {
    val item: ReadableItem = book.item ?: book.entry.asReadableItem()
    val title = book.item?.libraryBookTitle() ?: book.entry.title
    Column(
        modifier = modifier
            .alpha(
                when {
                    book.isMissing -> 0.55f
                    book.isFinished && selected == null && !everyBookIsRead -> 0.7f
                    else -> 1f
                },
            )
            .clip(RoundedCornerShape(UnifiedReaderThemeTokens.presentation.controlCornerRadius))
            .combinedClickable(onClick = onClick, onLongClick = onLongClick)
            .semantics { if (selected != null) this.selected = selected },
        verticalArrangement = Arrangement.spacedBy(UserListPageDefaults.titleGap),
    ) {
        Box(modifier = coverModifier.fillMaxWidth().aspectRatio(2f / 3f)) {
            cover(item, Modifier.fillMaxSize())
            TileMarks(number, selected, finished = book.isFinished && !everyBookIsRead)
        }
        Text(
            text = title,
            color = LocalLoopColors.current.onBackground,
            style = AppBookType.title(title).copy(fontSize = 18.sp, lineHeight = 21.sp),
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
        val line = if (book.isSeries) book.seriesRowLine(everyBookIsRead) else book.rowLine(showSource, everyBookIsRead)
        Text(
            text = listOfNotNull("Next".takeIf { isNext }, rating?.mark, line).joinToString(" · "),
            style = MaterialTheme.typography.bodySmall.copy(fontWeight = if (isNext) FontWeight.SemiBold else FontWeight.Normal),
            color = if (isNext) MaterialTheme.colorScheme.primary else MaterialTheme.colorScheme.onSurfaceVariant,
            maxLines = 1,
            overflow = TextOverflow.Ellipsis,
        )
    }
}

private val UserListBook.isSeries: Boolean get() = item?.let { it.sourceType == SourceType.KAVITA && it.isSeriesContainer() } == true

/** On a cover: its number in the list, and the check of a picked or a finished book. */
@Composable
private fun BoxScope.TileMarks(number: Int?, selected: Boolean?, finished: Boolean) {
    if (number != null) {
        Text(
            text = number.toString(),
            style = MaterialTheme.typography.labelMedium.copy(fontWeight = FontWeight.SemiBold, fontFeatureSettings = "tnum"),
            color = Color.White,
            modifier = Modifier
                .align(Alignment.TopStart)
                .padding(UserListPageDefaults.badgeInset)
                .background(Color.Black.copy(alpha = UserListPageDefaults.badgeAlpha), CircleShape)
                .padding(horizontal = UserListPageDefaults.badgePaddingH, vertical = UserListPageDefaults.badgePaddingV),
        )
    }
    when {
        selected != null -> AppRoundCheck(
            checked = selected,
            ringColor = Color.White,
            ringBackdrop = Color.Black.copy(alpha = UserListPageDefaults.ringBackdropAlpha),
            modifier = Modifier.align(Alignment.TopEnd).padding(UserListPageDefaults.badgeInset),
        )
        finished -> Box(
            modifier = Modifier
                .align(Alignment.TopEnd)
                .padding(UserListPageDefaults.badgeInset)
                .size(UserListPageDefaults.checkSize)
                .background(MaterialTheme.colorScheme.primary, CircleShape),
            contentAlignment = Alignment.Center,
        ) {
            Icon(
                imageVector = AppIcons.Check,
                contentDescription = "Finished",
                tint = MaterialTheme.colorScheme.onPrimary,
                modifier = Modifier.size(UserListPageDefaults.checkIconSize),
            )
        }
    }
}

/** A series row's line in a collection: "24 issues · Finished", "12 issues · 40%"; in Finished "24 issues". */
private fun UserListBook.seriesRowLine(everyBookIsRead: Boolean): String {
    if (isMissing) return "Not in your library"
    val issues = item?.seriesCountLabel()
    val reading = when {
        everyBookIsRead -> null
        isFinished -> "Finished"
        (progress?.fraction ?: 0f) > 0f -> progress?.percentLabel
        else -> null
    }
    return listOfNotNull(issues, reading).joinToString(" · ").ifEmpty { "Series" }
}

/** The line under a row's title: where it is in its series or who wrote it, where you are, and its source when the list mixes them. */
private fun UserListBook.rowLine(showSource: Boolean, everyBookIsRead: Boolean): String {
    val book = item.takeUnless { isMissing } ?: return if (isMissing) "Not in your library" else entry.title
    val context = book.libraryPrimaryText().takeUnless { it == book.libraryBookTitle() } ?: entry.secondaryText
    val reading = when {
        everyBookIsRead -> null
        isFinished -> "Finished"
        (progress?.fraction ?: 0f) > 0f -> progress?.pageLine() ?: progress?.percentLabel
        else -> null
    }
    return listOfNotNull(context, reading, book.sourceType.displayName().takeIf { showSource })
        .joinToString(" · ")
        .ifEmpty { book.format.name }
}
