package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import com.example.unifiedreader.ui.theme.ReaderPageColor

/** Solid [dot] for controls and quote bars. Readium applies its own 30% opacity to [tint]. */
enum class AppHighlightColors(
    val dot: Color,
    private val paper: Color,
    private val sepia: Color,
    private val grey: Color,
    private val dusk: Color,
) {
    Yellow(YellowDot, YellowPaper, YellowSepia, YellowGrey, YellowDusk),
    Blue(BlueDot, BluePaper, BlueSepia, BlueGrey, BlueDusk),
    Green(GreenDot, GreenPaper, GreenSepia, GreenGrey, GreenDusk),
    Pink(PinkDot, PinkPaper, PinkSepia, PinkGrey, PinkDusk);

    fun tint(page: ReaderPageColor): Color = when (page) {
        ReaderPageColor.Paper -> paper
        ReaderPageColor.Sepia -> sepia
        ReaderPageColor.Grey -> grey
        ReaderPageColor.Dusk -> dusk
        ReaderPageColor.Black -> dot
    }

    companion object {
        const val FillOpacity = 0.30f
    }
}

private val YellowDot = Color(0xFFFFD66E)
private val YellowPaper = Color(0xFFFFBD00)
private val YellowSepia = Color(0xFFFFBF00)
private val YellowGrey = Color(0xFFFFB900)
private val YellowDusk = Color(0xFFEDB327)
private val BlueDot = Color(0xFF8FD6FF)
private val BluePaper = Color(0xFF2999FF)
private val BlueSepia = Color(0xFF1889ED)
private val BlueGrey = Color(0xFF178AFA)
private val BlueDusk = Color(0xFF339DF6)
private val GreenDot = Color(0xFF9FE6A0)
private val GreenPaper = Color(0xFF32BC60)
private val GreenSepia = Color(0xFF1FA353)
private val GreenGrey = Color(0xFF1EB859)
private val GreenDusk = Color(0xFF40BD67)
private val PinkDot = Color(0xFFFFABCE)
private val PinkPaper = Color(0xFFFF609E)
private val PinkSepia = Color(0xFFF35492)
private val PinkGrey = Color(0xFFFF5496)
private val PinkDusk = Color(0xFFF0659E)
