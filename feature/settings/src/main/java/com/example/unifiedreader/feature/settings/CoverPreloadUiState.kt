package com.example.unifiedreader.feature.settings

data class CoverPreloadUiState(
    val isRunning: Boolean = false,
    val isClearingCache: Boolean = false,
    val progressFraction: Float? = null,
    val progressLabel: String? = null,
    val message: String? = null,
    val isError: Boolean = false,
    val failedItems: List<CoverPreloadFailureUiItem> = emptyList(),
    val result: CoverPreloadSummary? = null,
) {
    val runningLabel: String?
        get() = if (isRunning) progressLabel ?: message ?: "Preloading covers" else null

    val failedTitleCount: Int
        get() = result?.failedTitles ?: failedItems.size

    val canStart: Boolean
        get() = !isRunning && !isClearingCache

    val canRetryFailed: Boolean
        get() = !isRunning && !isClearingCache && failedItems.isNotEmpty()

    val canClearCache: Boolean
        get() = !isRunning && !isClearingCache
}

/** Counts from the last job. A single book can request several cover sizes. */
data class CoverPreloadSummary(val loaded: Int, val total: Int, val failedTitles: Int) {
    val fraction: Float
        get() = if (total > 0) (loaded.toFloat() / total).coerceIn(0f, 1f) else 0f
}

data class CoverPreloadFailureUiItem(
    val title: String,
    val variant: String,
    val reason: String,
)
