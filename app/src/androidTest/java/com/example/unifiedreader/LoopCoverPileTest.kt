package com.example.unifiedreader

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.ComponentActivity
import androidx.activity.enableEdgeToEdge
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.RectangleShape
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.graphics.painter.BitmapPainter
import androidx.compose.ui.graphics.painter.ColorPainter
import androidx.compose.ui.graphics.painter.Painter
import androidx.compose.ui.hapticfeedback.HapticFeedback
import androidx.compose.ui.hapticfeedback.HapticFeedbackType
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.layout.onPlaced
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalHapticFeedback
import androidx.compose.ui.platform.LocalLayoutDirection
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.click
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performSemanticsAction
import androidx.compose.ui.test.performTouchInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.LayoutDirection
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.test.platform.app.InstrumentationRegistry
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppCoverPile
import com.example.unifiedreader.ui.components.AppCoverPileState
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppCoverShape.comicPile
import com.example.unifiedreader.ui.components.AppCoverShape.coverSpine
import com.example.unifiedreader.ui.components.ComicPileStep
import com.example.unifiedreader.ui.components.LoopCoverField
import com.example.unifiedreader.ui.components.LoopCoverTones
import com.example.unifiedreader.ui.components.appCoverPileSemantics
import com.example.unifiedreader.ui.components.appCoverPileSwipe
import com.example.unifiedreader.ui.components.coverInk
import com.example.unifiedreader.ui.components.coverSecondInk
import com.example.unifiedreader.ui.components.loopCoverDepth
import com.example.unifiedreader.ui.components.loopCoverTones
import com.example.unifiedreader.ui.components.rememberAppCoverPileState
import com.example.unifiedreader.ui.theme.AppCoverSwatches
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import java.util.concurrent.atomic.AtomicInteger
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Rule
import org.junit.Test

/** The pile of covers under a finger, and the gallery of the pile, its colours and the stacks of issues. */
class LoopCoverPileTest {
    @get:Rule val rule = createAndroidComposeRule<ComponentActivity>()

    private var direction by mutableStateOf(LayoutDirection.Ltr)
    private var theme by mutableStateOf(ThemeMode.Graphite)
    private lateinit var pile: AppCoverPileState

    @Before
    fun fullScreen() = rule.runOnUiThread { rule.activity.enableEdgeToEdge() }

    @Test
    fun aSwipeTurnsThePileWithoutLayingItOutAgain() {
        val placed = AtomicInteger()
        val drawn = AtomicInteger()
        rule.setContent {
            CompositionLocalProvider(LocalLayoutDirection provides direction) {
                pile = rememberAppCoverPileState(count = 8)
                Box(
                    Modifier.fillMaxSize().testTag("window").appCoverPileSwipe(pile, 160.dp)
                        .appCoverPileSemantics(pile) { "Book ${it + 1}" },
                ) {
                    AppCoverPile(pile, DpSize(160.dp, 240.dp), Modifier.drawBehind {
                        if (pile.position >= 0f) drawn.incrementAndGet()
                    }) { index ->
                        Box(Modifier.fillMaxSize().testTag("cover-$index").onPlaced { placed.incrementAndGet() })
                    }
                }
            }
        }
        val window = rule.onNodeWithTag("window")
        window.assert(hasStateDescription("Book 1, 1 of 8"))

        // A slow drag moves the covers with the finger. Less than half a book: the same covers, in the same layout.
        rule.waitForIdle()
        val (placedAtRest, drawnAtRest) = placed.get() to drawn.get()
        val lay = middleOf(cover = 0)
        window.performTouchInput {
            down(center)
            repeat(10) { moveBy(Offset(-5.dp.toPx(), 0f), delayMillis = 40) }
        }
        rule.runOnIdle {
            assertTrue("${pile.position}", pile.position in 0.2f..0.49f)
            assertEquals("placed again", placedAtRest, placed.get())
            assertTrue("drawn $drawnAtRest, then $drawn", drawn.get() > drawnAtRest)
        }
        // The cover went exactly as far as the finger.
        assertEquals(-50f, middleOf(cover = 0) - lay, 1f)
        window.performTouchInput {
            advanceEventTime(200)
            up()
        }
        rule.runOnIdle { assertEquals(0f, pile.position, 0f) }

        flick(-1)
        window.assert(hasStateDescription("Book 2, 2 of 8"))
        flick(1)
        flick(1)
        window.assert(hasStateDescription("Book 8, 8 of 8"))
        // From right to left the next book lies on the left.
        direction = LayoutDirection.Rtl
        flick(1)
        window.assert(hasStateDescription("Book 1, 1 of 8"))
        // One step of TalkBack is one book.
        window.performSemanticsAction(SemanticsActions.SetProgress) { it(1f) }
        window.assert(hasStateDescription("Book 2, 2 of 8"))
    }

    @Test
    fun aHardThrowRunsThroughSeveralBooksAndEachIsFelt() {
        val ticks = AtomicInteger()
        val hand = object : HapticFeedback {
            override fun performHapticFeedback(hapticFeedbackType: HapticFeedbackType) {
                ticks.incrementAndGet()
            }
        }
        val taps = AtomicInteger()
        rule.setContent {
            CompositionLocalProvider(LocalHapticFeedback provides hand) {
                pile = rememberAppCoverPileState(count = 8)
                Box(
                    Modifier.fillMaxSize().testTag("window").appCoverPileSwipe(pile, 160.dp)
                        .pointerInput(Unit) { detectTapGestures { taps.incrementAndGet() } },
                ) {
                    AppCoverPile(pile, DpSize(160.dp, 240.dp)) { Box(Modifier.fillMaxSize()) }
                }
            }
        }
        val window = rule.onNodeWithTag("window")
        rule.waitForIdle()
        rule.mainClock.autoAdvance = false
        throwIt()
        rule.mainClock.advanceTimeBy(100)
        rule.runOnUiThread {
            assertEquals(5, pile.settled)
            assertTrue("${pile.position}", pile.isMoving && pile.position in 1f..4.5f)
        }
        // A tap on the way neither stops the pile nor opens the book it is heading for.
        window.performTouchInput { click(center) }
        rule.mainClock.advanceTimeBy(100)
        rule.runOnUiThread { assertTrue(pile.isMoving) }
        rule.mainClock.autoAdvance = true
        rule.waitForIdle()
        assertEquals(5f, pile.position, 0f)
        assertEquals(0, taps.get())
        assertEquals(5, ticks.get())
        window.performTouchInput { click(center) }
        rule.waitForIdle()
        assertEquals(1, taps.get())
    }

    @Test
    fun aThumbsArcTurnsThePileAndASteepDragScrollsThePage() {
        val list = LazyListState()
        rule.setContent {
            pile = rememberAppCoverPileState(count = 8)
            LazyColumn(Modifier.fillMaxSize(), list) {
                item {
                    Box(Modifier.fillMaxWidth().height(400.dp).testTag("window").appCoverPileSwipe(pile, 160.dp)) {
                        AppCoverPile(pile, DpSize(160.dp, 240.dp)) { Box(Modifier.fillMaxSize()) }
                    }
                }
                items(40) { Text("Row $it", Modifier.height(48.dp)) }
            }
        }
        fun drag(x: Float, y: Float) {
            rule.onNodeWithTag("window").performTouchInput {
                down(center)
                repeat(20) { moveBy(Offset(x.dp.toPx() / 20, y.dp.toPx() / 20), delayMillis = 16) }
                advanceEventTime(200)
                up()
            }
            rule.waitForIdle()
        }
        drag(-120f, -110f)
        assertEquals(1, pile.settled)
        assertEquals(0, list.firstVisibleItemScrollOffset)
        drag(-50f, -120f)
        assertEquals(1, pile.settled)
        assertTrue(list.firstVisibleItemScrollOffset > 0)
    }

    /** A slow drag, picture by picture every 30 dp, and a hard throw every 80 ms. */
    @Test
    fun stills() {
        rule.setContent {
            UnifiedReaderTheme(theme) {
                val books = rememberGalleryBooks()
                pile = rememberAppCoverPileState(count = books.size)
                PileScene(pile, books)
            }
        }
        rule.waitForIdle()
        val window = rule.onNodeWithTag("window")
        window.captureLoop("pile-drag-0")
        window.performTouchInput { down(center) }
        for (still in 1..5) {
            window.performTouchInput { repeat(6) { moveBy(Offset(-5.dp.toPx(), 0f), delayMillis = 16) } }
            window.captureLoop("pile-drag-$still")
        }
        window.performTouchInput {
            advanceEventTime(200)
            up()
        }
        rule.waitForIdle()
        assertEquals(1, pile.settled)
        window.captureLoop("pile-drag-6")
        rule.mainClock.autoAdvance = false
        throwIt()
        for (still in 0..12) {
            window.captureLoop("pile-throw-$still")
            rule.mainClock.advanceTimeBy(80)
        }
        rule.mainClock.autoAdvance = true
        rule.waitForIdle()
        // A tablet's covers are wider, so the same throw runs one book less.
        val phone = InstrumentationRegistry.getInstrumentation().targetContext.resources.configuration.screenWidthDp < 600
        assertEquals(if (phone) 6 else 5, pile.settled)
    }

    private fun middleOf(cover: Int): Float = rule.onNodeWithTag("cover-$cover", useUnmergedTree = true).fetchSemanticsNode()
        .boundsInRoot.center.x / rule.density.density

    /** [way] is where the finger goes: 1 to the right. */
    private fun flick(way: Int) {
        rule.onNodeWithTag("window").performTouchInput {
            down(center)
            repeat(4) { moveBy(Offset(way * 15.dp.toPx(), 0f), delayMillis = 25) }
            up()
        }
        rule.waitForIdle()
    }

    /** 2,700 dp a second to the left: five books on. */
    private fun throwIt() = rule.onNodeWithTag("window").performTouchInput {
        down(center)
        repeat(5) { moveBy(Offset(-27.dp.toPx(), 0f), delayMillis = 10) }
        up()
    }

    @Test
    fun gallery() {
        var scene by mutableStateOf(Scene.Pile)
        rule.setContent {
            UnifiedReaderTheme(theme) {
                val books = rememberGalleryBooks()
                pile = rememberAppCoverPileState(count = books.size)
                when (scene) {
                    Scene.Pile -> PileScene(pile, books)
                    Scene.Covers -> CoversScene(books)
                    Scene.Issues -> IssuesScene(books)
                }
            }
        }
        val size = if (rule.activity.resources.configuration.screenWidthDp < 600) "phone" else "tablet"
        for (mode in listOf(ThemeMode.Graphite, ThemeMode.Light, ThemeMode.HighContrast)) {
            theme = mode
            val name = "pile-$size-${if (mode == ThemeMode.Light) "paper" else mode.name.lowercase()}"
            scene = Scene.Covers
            rule.onRoot().captureLoop("$name-covers")
            scene = Scene.Issues
            rule.onRoot().captureLoop("$name-issues")
            scene = Scene.Pile
            rule.waitForIdle()
            rule.runOnIdle { pile.show(0) }
            rule.onRoot().captureLoop("$name-rest")
            rule.onNodeWithTag("window").performTouchInput {
                down(center)
                // Half of the 1.02 covers from one book to the next.
                val half = (if (size == "phone") 160.dp else 236.dp) * 0.51f
                moveBy(Offset(-half.toPx(), 0f), delayMillis = 100)
            }
            rule.onRoot().captureLoop("$name-half")
            rule.runOnIdle { assertEquals(0.5f, pile.position, 0.05f) }
            rule.onNodeWithTag("window").performTouchInput { up() }
            rule.waitForIdle()
        }
    }
}

private enum class Scene { Pile, Covers, Issues }

private class GalleryBook(val title: String, val author: String, val comic: Boolean, val art: Painter, val tones: LoopCoverTones)

/** Twenty of the design's own covers, and three without a colour. The pictures come from the app's cache (see LIBRARY_BUILD.md). */
@Composable
private fun rememberGalleryBooks(): List<GalleryBook> {
    val cache = LocalContext.current.cacheDir
    return remember {
        galleryTitles.map { (id, words) ->
            val picture = cache.resolve("loop-$id.jpg").takeIf { it.isFile }?.let { BitmapFactory.decodeFile(it.path) }
            val (title, author) = words.split(" / ")
            GalleryBook(
                title, author, comic = id in comicIds,
                art = picture?.let { BitmapPainter(it.asImageBitmap()) } ?: ColorPainter(Color.Gray),
                tones = loopCoverTones(picture?.let(::swatches)),
            )
        }
    }
}

/** Read by the Library's own function, which only its module can see. */
internal fun swatches(picture: Bitmap): AppCoverSwatches? {
    val small = Bitmap.createScaledBitmap(picture, 60, 90, true)
    val pixels = IntArray(small.width * small.height).also { small.getPixels(it, 0, small.width, 0, 0, small.width, small.height) }
    return Class.forName("com.example.unifiedreader.feature.library.LibraryCoverPaletteKt")
        .getMethod("coverSwatches", IntArray::class.java).invoke(null, pixels) as AppCoverSwatches?
}

@Composable
private fun BoxScope.GalleryCover(book: GalleryBook) {
    Image(
        book.art, contentDescription = null, contentScale = ContentScale.Crop,
        modifier = Modifier.fillMaxSize().then(if (book.comic) Modifier else Modifier.coverSpine()),
    )
}

private fun GalleryBook.shape() = if (comic) AppCoverShape.comicShape else AppCoverShape.shape

/** The header of the Library as the prototype draws it: 480 high on a phone, a pane beside the list on a tablet. */
@Composable
private fun PileScene(pile: AppCoverPileState, books: List<GalleryBook>) {
    val phone = LocalConfiguration.current.screenWidthDp < 600
    val colors = LocalLoopColors.current
    val cover = if (phone) DpSize(160.dp, 240.dp) else DpSize(236.dp, 354.dp)
    Box(Modifier.fillMaxSize().background(colors.background)) {
        val frame = if (phone) Modifier.fillMaxWidth().height(480.dp) else Modifier.width(PaneWidth).fillMaxHeight()
        // On a tablet the colour fills the whole window and the list lies on it, so the light falls in from behind the list.
        if (!phone) LoopCoverField(pile, books.map { it.tones }, Modifier.fillMaxSize())
        Box(
            frame.clip(RectangleShape).testTag("window")
                .appCoverPileSwipe(pile, cover.width).appCoverPileSemantics(pile) { books[it].title },
        ) {
            if (phone) LoopCoverField(pile, books.map { it.tones }, Modifier.fillMaxSize())
            AppCoverPile(
                pile, cover, Modifier.offset(y = 112.dp).clearAndSetSemantics {}, shape = { books[it].shape() },
            ) { GalleryCover(books[it]) }
            val book = books[pile.front]
            Column(
                Modifier.fillMaxWidth().offset(y = if (phone) 367.dp else 490.dp).padding(horizontal = 24.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(
                    book.title, color = colors.coverInk, maxLines = 1, overflow = TextOverflow.Ellipsis,
                    style = MaterialTheme.typography.displaySmall.copy(
                        fontSize = if (phone) 27.sp else 31.sp, lineHeight = 34.sp,
                        fontWeight = FontWeight.ExtraBold, letterSpacing = (-1.4).sp,
                    ),
                )
                Text(book.author, color = colors.coverSecondInk, fontSize = 15.sp, fontWeight = FontWeight.SemiBold)
            }
        }
        if (!phone) {
            val list = RoundedCornerShape(topStart = 28.dp, bottomStart = 28.dp)
            Box(Modifier.fillMaxSize().padding(start = PaneWidth).background(colors.background, list))
        }
    }
}

/** Every cover on its own colours, with white words: the place to see mud. */
@Composable
private fun CoversScene(books: List<GalleryBook>) {
    val phone = LocalConfiguration.current.screenWidthDp < 600
    val colors = LocalLoopColors.current
    Column(Modifier.fillMaxSize().background(colors.background)) {
        books.chunked(if (phone) 4 else 8).forEach { row ->
            Row(Modifier.weight(1f)) {
                row.forEach { book ->
                    Box(Modifier.weight(1f).fillMaxHeight()) {
                        LoopCoverField(book.tones, Modifier.fillMaxSize())
                        Column(
                            Modifier.fillMaxSize().padding(if (phone) 8.dp else 14.dp),
                            Arrangement.Center, Alignment.CenterHorizontally,
                        ) {
                            Box(
                                Modifier.fillMaxWidth(if (phone) 0.62f else 0.55f).aspectRatio(2f / 3)
                                    .loopCoverDepth(book.shape()).clip(book.shape()),
                            ) { GalleryCover(book) }
                            Text(
                                book.title, Modifier.padding(top = 6.dp), color = colors.coverInk, fontSize = if (phone) 10.sp else 13.sp,
                                lineHeight = if (phone) 12.sp else 16.sp, fontWeight = FontWeight.ExtraBold, maxLines = 1,
                                overflow = TextOverflow.Ellipsis, textAlign = TextAlign.Center,
                            )
                            Text(
                                book.author, color = colors.coverSecondInk, fontSize = if (phone) 9.sp else 12.sp,
                                lineHeight = if (phone) 11.sp else 15.sp, maxLines = 1,
                            )
                        }
                    }
                }
                repeat((if (phone) 4 else 8) - row.size) { Box(Modifier.weight(1f)) }
            }
        }
    }
}

/** A comic series on the page: with its issues, while they load, and as it looks today. */
@Composable
private fun IssuesScene(books: List<GalleryBook>) {
    val phone = LocalConfiguration.current.screenWidthDp < 600
    val colors = LocalLoopColors.current
    val comics = books.filter { it.comic }
    val (next, near, far) = comics
    Column(
        Modifier.fillMaxSize().background(colors.background).padding(24.dp).padding(top = 32.dp),
        verticalArrangement = Arrangement.spacedBy(24.dp),
    ) {
        for ((width, step) in listOf(163.dp to ComicPileStep.Wide, 96.dp to ComicPileStep.Close)) {
            val stacks = listOf(
                "The next issues" to listOf(near.art, far.art), "One has arrived" to listOf(near.art, null), "Loading" to emptyList(),
            )
            Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
                stacks.take(if (phone && width > 100.dp) 2 else 3).forEach { (label, issues) ->
                    Column {
                        Box(
                            Modifier.width(width).aspectRatio(2f / 3).padding(end = step.aside * 2, bottom = step.down * 2)
                                .comicPile(colors.background, step, issues)
                                .loopCoverDepth(AppCoverShape.comicShape).clip(AppCoverShape.comicShape),
                        ) { GalleryCover(next) }
                        Text(label, Modifier.padding(top = 8.dp), color = colors.muted, fontSize = 13.sp)
                    }
                }
            }
        }
    }
}

private val PaneWidth = 408.dp
private val comicIds = setOf("c1", "c2", "c3", "c4")
private val galleryTitles = listOf(
    "5" to "Glass Meridian / J. R. Okafor", "3" to "The Salt Orchard / Ines Marlow", "20" to "How to Lose a Moon / Dee Calloway",
    "4" to "Дом у реки / Илья Горский", "9" to "A Field Guide to Fog / Mae Blake", "c1" to "Neon Ronin / Issue 4 of 12",
    "17" to "Brass Equator / J. R. Okafor", "23" to "A Parliament of Ravens / Pip Hallow", "30" to "Nine Rooms in the Dark / Liv Reed",
    "8" to "Quiet Engines / Neil Voss", "7" to "Paper Cranes / Hana Moriya", "c2" to "Neon Ronin / Issue 5 of 12",
    "18" to "Small Weather / Tomas Reyes", "24" to "Low Tide Kitchen / Marguerite Sol", "28" to "Winter Arithmetic / Sabine Kroll",
    "22" to "Тихий сад / Анна Левицкая", "32" to "The Slow Machine / Neil Voss", "c3" to "Neon Ronin / Issue 6 of 12",
    "13" to "Saltwater Psalms / Rae Moore", "29" to "The Honey Thieves / Abel Quist",
    "grey" to "Untitled / Grey", "black" to "Untitled / Black", "white" to "Untitled / White",
    "c4" to "Blood Moon Rising / Issue 7 of 18",
)
