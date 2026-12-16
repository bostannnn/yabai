package com.example.unifiedreader.feature.journal

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.SyncState
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.theme.UnifiedReaderDefaultPresentationTokens

internal fun reviewSyncNotice(source: SourceType): String? =
    if (source.profile.localJournalWriteSyncState == SyncState.DIRTY) "Connected services can sync reviews." else null

@Composable
internal fun JournalReviewField(
    state: JournalReviewState,
    source: SourceType,
    modifier: Modifier = Modifier,
    showLabel: Boolean = true,
) {
    val notice = reviewSyncNotice(source)
    AppTextField(
        value = state.reviewText,
        onValueChange = { state.reviewText = it },
        label = if (showLabel) { { Text("Review") } } else null,
        placeholder = { Text("Write a review") },
        supportingText = if (notice != null) { { Text(notice) } } else null,
        minLines = 3,
        shape = RoundedCornerShape(UnifiedReaderDefaultPresentationTokens.controlCornerRadius),
        modifier = modifier.fillMaxWidth(),
    )
}
