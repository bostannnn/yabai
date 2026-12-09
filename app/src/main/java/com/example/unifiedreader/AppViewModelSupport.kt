package com.example.unifiedreader

internal typealias AppUiStateProvider = () -> AppUiState
internal typealias AppUiStateUpdater = ((AppUiState) -> AppUiState) -> Unit

internal inline fun <T, R> Iterable<T>.associateNotNull(
    transform: (T) -> Pair<String, R>?,
): Map<String, R> = buildMap {
    for (element in this@associateNotNull) {
        val pair = transform(element) ?: continue
        put(pair.first, pair.second)
    }
}
