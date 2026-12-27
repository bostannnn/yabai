package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.lerp
import com.example.unifiedreader.ui.theme.ReaderPageColors
import com.example.unifiedreader.ui.theme.UnifiedReaderThemeTokens

/**
 * What lies around a comic's or a PDF's page, for the film that opens the book and for the opening and error
 * screens. The canvas is dark in every theme, so the text stays light; the raised surface takes the canvas's hue.
 */
@Composable
fun readerCanvasColors(): ReaderPageColors {
    val canvas = UnifiedReaderThemeTokens.colors.readerCanvas
    return remember(canvas) {
        ReaderPageColors(
            page = canvas,
            text = CanvasText,
            number = CanvasNumber,
            raised = lerp(canvas, CanvasText, RaisedShare),
        )
    }
}

private val CanvasText = Color(0xFFE7EAEE)
private val CanvasNumber = Color(0xFF8A9099)
private const val RaisedShare = 0.08f
