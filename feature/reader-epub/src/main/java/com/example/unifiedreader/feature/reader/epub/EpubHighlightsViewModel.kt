package com.example.unifiedreader.feature.reader.epub

import com.example.unifiedreader.core.common.ApplicationScope
import kotlinx.coroutines.CoroutineScope
import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.example.unifiedreader.feature.annotations.AnnotationItem
import com.example.unifiedreader.feature.annotations.AnnotationStore
import com.example.unifiedreader.feature.reader.preferences.ReaderPageColorPreferencesStore
import dagger.hilt.android.lifecycle.HiltViewModel
import javax.inject.Inject

/** One instance per annotation item. Only the toast host and store collector rebind on rotation. */
@HiltViewModel
internal class EpubHighlightsViewModel @Inject constructor(
    private val store: AnnotationStore,
    @ApplicationScope private val undo: CoroutineScope? = null,
) : ViewModel() {
    private var controller: EpubHighlights? = null

    fun highlights(item: AnnotationItem, colors: ReaderPageColorPreferencesStore): EpubHighlights =
        controller ?: EpubHighlights(
            store, item, colors, viewModelScope, toast = null, undoScope = undo ?: viewModelScope,
        ).also { controller = it }
}
