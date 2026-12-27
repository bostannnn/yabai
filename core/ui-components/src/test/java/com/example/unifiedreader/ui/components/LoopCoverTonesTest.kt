package com.example.unifiedreader.ui.components

import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.compositeOver
import androidx.compose.ui.graphics.toArgb
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.Hsl
import com.example.unifiedreader.ui.theme.contrastRatio
import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

/** White text on the colours of a cover, for every hue and for covers without one. */
class LoopCoverTonesTest {
    private val cases: Map<String, AppCoverSwatches?> = buildMap {
        // Bright and dark covers of every hue: the accent decides, whatever the cover's main colours are.
        for (hue in 0 until 360) put("hue-$hue", AppCoverSwatches(BLACK, WHITE, Hsl(hue.toFloat(), 0.8f, 0.5f).toArgb()))
        for (hue in 0 until 360 step 15) {
            put("dark-hue-$hue", Hsl(hue.toFloat(), 0.6f, 0.12f).toArgb().let { AppCoverSwatches(it, BLACK, null) })
        }
        for (hue in 0 until 360 step 15) {
            put("quiet-hue-$hue", Hsl(hue.toFloat(), 0.18f, 0.35f).toArgb().let { AppCoverSwatches(it, GREY, null) })
        }
        put("quiet-second-colour", AppCoverSwatches(0xFFB5BFC2.toInt(), 0xFF142A41.toInt(), null))
        // A green cover with orange berries, a navy one with a coral sun, a white moon over lavender hills, cream with a red bird.
        put("green-with-berries", AppCoverSwatches(0xFF1A483A.toInt(), 0xFF416F59.toInt(), 0xFFF0A04B.toInt()))
        put("navy-with-a-sun", AppCoverSwatches(0xFF181D3B.toInt(), 0xFFFB744D.toInt(), 0xFFFB744D.toInt()))
        put("quiet-navy-with-berries", AppCoverSwatches(0xFF253241.toInt(), 0xFF49596A.toInt(), 0xFFEFA354.toInt()))
        put("dark-sage", AppCoverSwatches(0xFF34452D.toInt(), 0xFFEAE8CE.toInt(), null))
        put("moon-over-lavender", AppCoverSwatches(0xFF1E1D22.toInt(), 0xFFE7E0CE.toInt(), 0xFF9094C1.toInt()))
        put("cream-with-a-bird", AppCoverSwatches(0xFFF2E3CC.toInt(), 0xFFD6BFAD.toInt(), 0xFFE15641.toInt()))
        put("grey", AppCoverSwatches(GREY, 0xFF909090.toInt(), null))
        put("black", AppCoverSwatches(BLACK, BLACK, null))
        put("white", AppCoverSwatches(WHITE, WHITE, null))
        put("black-and-white", AppCoverSwatches(BLACK, WHITE, null))
        put("cream", AppCoverSwatches(0xFFEFE8DA.toInt(), 0xFF1B1B1B.toInt(), null))
        put("not-read-yet", null)
    }

    @Test
    fun `white text reads on every tone of every cover`() {
        for ((name, cover) in cases) {
            val tones = loopCoverTones(cover)
            assertContrast(name, Color.White, tones.deep, DeepContrast)
            assertContrast(name, Color.White, tones.glow, GlowContrast)
            assertContrast(name, Color.White, tones.night, DeepContrast)
            // The second line of text is thinner white.
            for (ground in listOf(tones.deep, tones.glow, tones.night)) {
                assertContrast(name, Color.White.copy(alpha = SecondInkAlpha).compositeOver(ground), ground, SMALL_TEXT)
            }
            // The rail's places that aren't open. At the window's start edge it gets no brighter than the light at the side.
            val side = tones.mixedWith(LoopCoverTones(tones.glow, tones.glow, tones.glow), SidePoolGlow).deep
            for (ground in listOf(tones.deep, side, tones.night)) {
                assertContrast(name, Color.White.copy(alpha = RailUnchosenAlpha).compositeOver(ground), ground, SMALL_TEXT)
            }
        }
    }

    @Test
    fun `text stays readable while one cover's colour turns into another's`() {
        for (hue in 0 until 360 step 5) {
            for (other in listOf(0f, 47f, 60f, 120f, 240f, 300f).map(::loopCoverTonesOf) + loopCoverTones(null)) {
                val between = loopCoverTonesOf(hue.toFloat()).mixedWith(other, 0.5f)
                assertContrast("$hue", Color.White, between.deep, DeepContrast - ROUNDING)
                assertContrast("$hue", Color.White, between.glow, GlowContrast - ROUNDING)
            }
        }
    }

    @Test
    fun `a cover keeps its hue, and one without colour is a neutral slate`() {
        val slate = loopCoverTones(null)
        for (name in listOf("grey", "black", "white", "black-and-white", "cream")) assertEquals(name, slate, loopCoverTones(cases[name]))
        assertTrue(Hsl.of(slate.deep.toArgb()).s < 0.2f)
        // A dark blue cover has no accent, but it isn't grey.
        assertEquals(loopCoverTonesOf(210f).deep.hue(), loopCoverTones(cases["dark-hue-210"]).deep.hue(), 3f)
        assertEquals(211f, loopCoverTones(cases["quiet-second-colour"]).deep.hue(), 3f)
        assertEquals(120f, loopCoverTones(cases["hue-120"]).deep.hue(), 3f)
        // The ground follows the cover, not its smallest vivid colour; a large vivid colour does lead, and paper doesn't.
        assertEquals(162f, loopCoverTones(cases["green-with-berries"]).deep.hue(), 3f)
        assertEquals(212f, loopCoverTones(cases["quiet-navy-with-berries"]).deep.hue(), 3f)
        assertEquals(103f, loopCoverTones(cases["dark-sage"]).deep.hue(), 3f)
        assertEquals(13f, loopCoverTones(cases["navy-with-a-sun"]).deep.hue(), 3f)
        assertEquals(235f, loopCoverTones(cases["moon-over-lavender"]).deep.hue(), 3f)
        assertEquals(8f, loopCoverTones(cases["cream-with-a-bird"]).deep.hue(), 3f)
        // Quiet covers have a quieter ground of the same hue.
        val (quiet, vivid) = listOf("quiet-hue-120", "hue-120").map { Hsl.of(loopCoverTones(cases[it]).deep.toArgb()) }
        assertEquals(vivid.h, quiet.h, 3f)
        assertTrue("${quiet.s} and ${vivid.s}", quiet.s < vivid.s - 0.1f)
        // Yellow goes towards copper.
        assertEquals(43f, loopCoverTones(cases["hue-55"]).deep.hue(), 3f)
    }

    /** The iPhone compares its tones with this file. `YABAI_IOS_FIXTURES_DIR=<dir>` writes it there. */
    @Test
    fun `the fixture for the iPhone holds these tones`() {
        val json = buildString {
            append("{\"functions\":{\"loopCoverTones\":[")
            cases.entries.joinTo(this, ",") { (name, cover) ->
                val input = cover?.let {
                    "{\"type\":\"AppCoverSwatches\",\"ambient\":${it.ambient}," +
                        "\"ambientSecond\":${it.ambientSecond},\"accent\":${it.accent}}"
                }
                val tones = loopCoverTones(cover)
                val output = "{\"type\":\"LoopCoverTones\",\"deep\":${tones.deep.toArgb()},\"glow\":${tones.glow.toArgb()}," +
                    "\"night\":${tones.night.toArgb()}}"
                "\n{\"name\":\"$name\",\"input\":{\"cover\":$input},\"output\":$output}"
            }
            append("\n]}}\n")
        }
        System.getenv("YABAI_IOS_FIXTURES_DIR")?.takeIf(String::isNotBlank)?.let { directory ->
            File(directory).mkdirs()
            File(directory, FIXTURE).writeText(json)
        }
        assertEquals(File("src/test/fixtures", FIXTURE).readText(), json)
    }

    private fun Color.hue() = Hsl.of(toArgb()).h

    private fun assertContrast(name: String, ink: Color, ground: Color, least: Double) {
        val contrast = contrastRatio(ink.toArgb(), ground.toArgb())
        assertTrue("$name: $contrast on ${Integer.toHexString(ground.toArgb())}", contrast >= least)
    }

    private companion object {
        const val FIXTURE = "LoopCoverTones.json"
        const val BLACK = 0xFF000000.toInt()
        const val WHITE = 0xFFFFFFFF.toInt()
        const val GREY = 0xFF808080.toInt()
        const val SMALL_TEXT = 4.5
        const val ROUNDING = 0.05
    }
}
