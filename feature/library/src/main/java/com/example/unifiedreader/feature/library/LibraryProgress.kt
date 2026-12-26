package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryReadingStatus
import com.example.unifiedreader.ui.components.appProgressFill
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal val ItemProgressSummary.isComplete: Boolean
    get() = isFinished || fraction >= 0.999f

internal val ItemProgressSummary.hasStarted: Boolean
    get() = fraction > 0f

/**
 * Not started, in progress or finished: the one answer for the reading shelf, the library's heading and
 * Filters, a list's Filters, smart lists and the list Finished. A book that was only opened
 * ([ItemProgressSummary.isJustStarted]) is not started yet.
 */
fun ItemProgressSummary?.readingStatus(): LibraryReadingStatus = when {
    this == null || isJustStarted -> LibraryReadingStatus.NOT_STARTED
    isComplete -> LibraryReadingStatus.FINISHED
    else -> LibraryReadingStatus.IN_PROGRESS
}

/** The same for a series shown as one title, from its [issues]: in progress once one of them is begun or read. */
fun seriesReadingStatus(issues: List<ItemProgressSummary?>): LibraryReadingStatus {
    val statuses = issues.map { progress -> progress.readingStatus() }
    return when {
        statuses.all { status -> status == LibraryReadingStatus.FINISHED } -> LibraryReadingStatus.FINISHED
        statuses.all { status -> status == LibraryReadingStatus.NOT_STARTED } -> LibraryReadingStatus.NOT_STARTED
        else -> LibraryReadingStatus.IN_PROGRESS
    }
}

/**
 * The reading-progress bar on a cover, in the grid, the shelves, and the shelf browser alike: a
 * 4 dp pill inset 7 dp from the cover's sides and bottom, the accent
 * over a dark track. Callers align it to the bottom and give it the cover's width.
 */
@Composable
fun LibraryCoverProgressBar(
    fraction: Float,
    modifier: Modifier = Modifier,
) {
    val colors = LocalLoopColors.current
    Box(
        modifier = modifier
            .padding(
                start = LibraryCoverProgressBarInset,
                end = LibraryCoverProgressBarInset,
                bottom = LibraryCoverProgressBarInset,
            )
            .height(LibraryCoverProgressBarHeight)
            .clip(CircleShape)
            .appProgressFill(
                fraction = fraction.coerceIn(0f, 1f),
                progressColor = colors.action,
                trackColor = Color.Black.copy(alpha = 0.42f),
            ),
    )
}

private val LibraryCoverProgressBarHeight = 4.dp
private val LibraryCoverProgressBarInset = 7.dp
