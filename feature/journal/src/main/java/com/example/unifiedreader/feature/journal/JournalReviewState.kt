package com.example.unifiedreader.feature.journal

import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.mapSaver
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue

@Stable
class JournalReviewState(
    initialRating: Int?,
    initialReviewText: String,
) {
    private var rating by mutableStateOf(initialRating)
    private var text by mutableStateOf(initialReviewText)
    private var editedRating = false
    internal var editedText = false
        private set

    var selectedRating: Int?
        get() = rating
        set(value) {
            editedRating = true
            rating = value
        }

    var reviewText: String
        get() = text
        set(value) {
            editedText = true
            text = value
        }

    // The first snapshot can arrive late. A later echo of a star tap must not replace a draft.
    internal fun applySnapshot(savedRating: Int?, savedText: String) {
        if (!editedRating) rating = savedRating
        if (!editedText) text = savedText
    }

    internal companion object {
        fun saver(itemId: String, initialRating: Int?, initialReviewText: String) = mapSaver(
            save = { state: JournalReviewState ->
                buildMap {
                    put("item", itemId)
                    if (state.editedRating) put("rating", state.selectedRating)
                    if (state.editedText) put("text", state.reviewText)
                }
            },
            restore = { saved ->
                JournalReviewState(initialRating, initialReviewText).apply {
                    if (saved["item"] == itemId) {
                        if ("rating" in saved) selectedRating = saved["rating"] as? Int
                        if ("text" in saved) reviewText = saved["text"] as String
                    }
                }
            },
        )
    }
}

@Composable
fun rememberJournalReviewState(
    itemId: String,
    initialRating: Int?,
    initialReviewText: String,
): JournalReviewState {
    val state = rememberSaveable(itemId, saver = JournalReviewState.saver(itemId, initialRating, initialReviewText)) {
        JournalReviewState(initialRating, initialReviewText)
    }
    SideEffect { state.applySnapshot(initialRating, initialReviewText) }
    return state
}

fun shouldSaveJournalReview(
    initialRating: Int?,
    initialReviewText: String,
    rating: Int?,
    reviewText: String,
): Boolean =
    initialRating != null ||
        initialReviewText.isNotBlank() ||
        rating != null ||
        reviewText.isNotBlank()
