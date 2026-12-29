@file:OptIn(ExperimentalReadiumApi::class)

package com.example.unifiedreader.feature.reader.epub

import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.snapshotFlow
import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.feature.annotations.Annotation
import com.example.unifiedreader.feature.annotations.AnnotationColor
import com.example.unifiedreader.ui.components.AppHighlightColors
import com.example.unifiedreader.ui.theme.ReaderPageColor
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.flow.distinctUntilChanged
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import org.readium.r2.navigator.DecorableNavigator
import org.readium.r2.navigator.Decoration
import org.readium.r2.navigator.epub.EpubNavigatorFragment
import org.readium.r2.shared.ExperimentalReadiumApi

internal const val EpubHighlightsGroup = "book-highlights"

internal fun AnnotationColor.palette(): AppHighlightColors = when (this) {
    AnnotationColor.Yellow -> AppHighlightColors.Yellow
    AnnotationColor.Blue -> AppHighlightColors.Blue
    AnnotationColor.Green -> AppHighlightColors.Green
    AnnotationColor.Pink -> AppHighlightColors.Pink
}

internal fun Annotation.decoration(page: ReaderPageColor): Decoration? {
    val locator = deserializeLocator(passage.locatorJson) ?: return null
    // Readium's default active Highlight template already paints a matching underline.
    val style = Decoration.Style.Highlight(tint = color.palette().tint(page).toArgb(), isActive = !note.isNullOrBlank())
    return Decoration(id = id, locator = locator, style = style)
}

@Composable
internal fun EpubHighlightsDecorations(
    navigator: EpubNavigatorFragment?,
    highlights: EpubHighlights,
    page: ReaderPageColor,
) {
    if (navigator == null) return
    DisposableEffect(navigator, highlights) {
        val listener = object : DecorableNavigator.Listener {
            override fun onDecorationActivated(event: DecorableNavigator.OnActivatedEvent): Boolean =
                highlights.open(event.decoration.id)
        }
        navigator.addDecorationListener(EpubHighlightsGroup, listener)
        onDispose { navigator.removeDecorationListener(listener) }
    }
    LaunchedEffect(navigator, highlights, page) {
        snapshotFlow { highlights.marks }
            .map { marks -> marks.mapNotNull { it.decoration(page) } }
            .distinctUntilChanged()
            .flowOn(Dispatchers.Default)
            .collect { navigator.applyDecorations(it, EpubHighlightsGroup) }
    }
}
