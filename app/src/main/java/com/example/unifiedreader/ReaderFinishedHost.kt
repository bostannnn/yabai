package com.example.unifiedreader

import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.feature.journal.JournalFinishedNext
import com.example.unifiedreader.feature.journal.JournalFinishedScreen
import com.example.unifiedreader.feature.journal.rememberJournalReviewState
import com.example.unifiedreader.feature.journal.shouldSaveJournalReview
import com.example.unifiedreader.feature.library.libraryBookTitle
import com.example.unifiedreader.feature.library.LibraryCoverImageVariant
import com.example.unifiedreader.feature.library.VisibleResolvedLibraryCover
import com.example.unifiedreader.feature.library.animateCoverColors
import com.example.unifiedreader.feature.library.rememberLibraryCoverColors
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.journal.JournalItemRef
import com.example.unifiedreader.ui.theme.AppCoverColors

/**
 * The Finished screen over the reader once a book is done (`readerCompletionState`): the rating
 * saves on tap; the note saves when the screen closes, whichever way it closes.
 */
@Composable
internal fun ReaderFinishedHost(
    uiState: AppUiState,
    viewModel: AppViewModel,
    listsViewModel: AppListsViewModel? = null,
) {
    val completionState = uiState.readerCompletionState ?: return
    val item = uiState.items.firstOrNull { it.id == completionState.itemId }
        ?: uiState.selectedItem?.takeIf { it.id == completionState.itemId }
        ?: return
    val nextItem = completionState.nextItemId?.let { nextItemId ->
        uiState.items.firstOrNull { item -> item.id == nextItemId }
    }
    val entry = uiState.journalSnapshot.entryByItemId[item.id]
    val reviewState = rememberJournalReviewState(
        itemId = item.id,
        initialRating = entry?.rating,
        initialReviewText = entry?.reviewText.orEmpty(),
    )
    val journalItem = item.toJournalItemRef()
    val saveReviewIfNeeded = {
        if (shouldSaveJournalReview(
                initialRating = entry?.rating,
                initialReviewText = entry?.reviewText.orEmpty(),
                rating = reviewState.selectedRating,
                reviewText = reviewState.reviewText,
            )
        ) {
            viewModel.saveJournalEntry(
                item = journalItem.copy(editRating = false, editReview = reviewState.editedText),
                rating = reviewState.selectedRating,
                reviewText = reviewState.reviewText,
            )
        }
    }
    val colors = finishedColors(item, viewModel)

    JournalFinishedScreen(
        item = item,
        title = item.libraryPrimaryText(),
        subtitle = item.librarySecondaryText(),
        colors = colors,
        reviewState = reviewState,
        coverContent = { coverItem, modifier ->
            VisibleResolvedLibraryCover(
                item = coverItem,
                coverImageUrlProvider = viewModel::coverImageUrlFor,
                onCoverVisible = viewModel::ensureCoverCached,
                imageVariant = if (coverItem.id == item.id) LibraryCoverImageVariant.Grid else LibraryCoverImageVariant.ShelfRow,
                modifier = modifier,
            )
        },
        onRatingSelected = { rating ->
            viewModel.saveJournalEntry(
                item = journalItem.copy(editReview = false),
                rating = rating,
                reviewText = reviewState.reviewText,
            )
        },
        backLabel = if (uiState.readerListContext?.itemIds?.contains(item.id) == true) "Back to the list" else "Back to library",
        onBackToLibrary = {
            saveReviewIfNeeded()
            // Leaving clears the completion too; the reader saves its place as it closes.
            viewModel.onBackPressed()
        },
        onDismiss = {
            saveReviewIfNeeded()
            viewModel.dismissReaderCompletion()
        },
        next = nextItem?.let { next ->
            val series = next.libraryPrimaryText()
            val name = next.librarySecondaryText()
            // Chosen by the list the book was opened from: say so, and where in it.
            val list = uiState.readerListContext?.takeIf { context ->
                item.id in context.itemIds && next.id in context.itemIds
            }
            JournalFinishedNext(
                item = next,
                title = if (list != null) next.libraryBookTitle() else name ?: series,
                label = when {
                    list != null -> "Up next in ${list.title} \u00b7 ${list.itemIds.indexOf(next.id) + 1} of ${list.itemIds.size}"
                    name != null -> "Up next in $series"
                    else -> "Up next"
                },
                onRead = {
                    saveReviewIfNeeded()
                    viewModel.startReaderCompletionNextItem()
                },
            )
        },
    )
    if (listsViewModel != null) ListFinishedOverFinished(uiState, item, listsViewModel, viewModel)
}

/** The cover's colours, as on the reading card; the raised ground until they are known, without a cover, and in high contrast. */
@Composable
private fun finishedColors(item: ReadableItem, viewModel: AppViewModel): AppCoverColors {
    val scheme = MaterialTheme.colorScheme
    val loop = LocalLoopColors.current
    val plain = AppCoverColors(
        tintStart = loop.raised,
        tintEnd = loop.raised,
        content = loop.onBackground,
        track = loop.hair,
        accent = loop.action,
        onAccent = loop.onAction,
        accentContainer = scheme.primaryContainer,
        onAccentContainer = scheme.onPrimaryContainer,
    )
    val cover = rememberLibraryCoverColors(item, viewModel::coverImageUrlFor)
    return animateCoverColors(cover?.takeUnless { loop.highContrast } ?: plain)
}

private fun ReadableItem.toJournalItemRef(): JournalItemRef = JournalItemRef(
    itemId = id,
    sourceType = sourceType,
    libraryId = libraryId,
    itemTitle = title,
    itemPrimaryText = libraryPrimaryText(),
    itemSecondaryText = librarySecondaryText(),
    coverUrl = coverUrl,
    itemKind = kind,
    format = format,
)
