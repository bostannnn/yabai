package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf

/** Reader chrome waits for the host, never the page loader. */
@Stable
class ReaderStage(private val quiet: () -> Boolean) {
    val isQuiet: Boolean get() = quiet()
    var opening by mutableStateOf<ReaderOpeningState?>(null)
        internal set
}

internal val LocalReaderStage = staticCompositionLocalOf<ReaderStage?> { null }
