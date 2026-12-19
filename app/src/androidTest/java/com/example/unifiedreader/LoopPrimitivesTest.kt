package com.example.unifiedreader

import android.graphics.BitmapFactory
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.aspectRatio
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.key
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assert
import androidx.compose.ui.test.assertHasClickAction
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.assertIsNotEnabled
import androidx.compose.ui.test.assertIsOn
import androidx.compose.ui.test.assertIsSelected
import androidx.compose.ui.test.assertTextContains
import androidx.compose.ui.test.assertWidthIsAtLeast
import androidx.compose.ui.test.hasStateDescription
import androidx.compose.ui.test.junit4.v2.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.onRoot
import androidx.compose.ui.test.performClick
import androidx.compose.ui.test.performScrollTo
import androidx.compose.ui.test.performTextInput
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.BookMetadata
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.feature.downloads.DownloadsButtonState
import com.example.unifiedreader.feature.downloads.DownloadsToolbarButton
import com.example.unifiedreader.feature.library.LibraryBrowseOptionsMenu
import com.example.unifiedreader.feature.library.LibraryCover
import com.example.unifiedreader.feature.library.LibraryCoverMarks
import com.example.unifiedreader.feature.library.LibraryFiltersChip
import com.example.unifiedreader.feature.library.LibraryTopBarMoreMenu
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButton
import com.example.unifiedreader.feature.library.menu.LibraryItemMenuButtonStyle
import com.example.unifiedreader.feature.library.ratingBadgeState
import com.example.unifiedreader.feature.settings.ThemeMode
import com.example.unifiedreader.ui.components.AppBookRow
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppCoverShape
import com.example.unifiedreader.ui.components.AppDivider
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppSearchField
import com.example.unifiedreader.ui.components.AppSegment
import com.example.unifiedreader.ui.components.AppSegmentedRow
import com.example.unifiedreader.ui.components.AppSettingsRow
import com.example.unifiedreader.ui.components.AppSwitch
import com.example.unifiedreader.ui.components.AppTabPill
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.components.AppTonalButton
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIconStyle
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.LoopMembershipRow
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopViewTab
import com.example.unifiedreader.ui.components.appSkeletonPulse
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType
import com.example.unifiedreader.ui.theme.UnifiedReaderTheme
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test

/** Production controls on a synthetic catalog. Only the test target exposes these panels. */
class LoopPrimitivesTest {
    @get:Rule val rule = createComposeRule()

    @Test
    fun libraryControls() {
        var opened = false
        panel("Library controls", "libraryControls", close = false) {
            Row(Modifier.fillMaxWidth(), Arrangement.SpaceEvenly) {
                LoopIconButton(AppIcons.HideShelves, "Hide shelves", {})
                LoopIconButton(AppIcons.Search, "Search", {}, style = LoopIconStyle.Plain)
                DownloadsToolbarButton(DownloadsButtonState(), { opened = true })
                LibraryTopBarMoreMenu(onImportFile = {})
                LoopIconButton(AppIcons.Close, "Close", {}, iconSize = 18.dp)
            }
            listOf("Downloaded", "Finished", "Selected", "Rated", "Progress", "Loading").chunked(3).forEach { labels ->
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(14.dp)) {
                    labels.forEach { label -> MarkSample(label, Modifier.weight(1f)) }
                }
            }
            var finished by remember { mutableStateOf(false) }
            Row(verticalAlignment = Alignment.CenterVertically) {
                Row(
                    Modifier.weight(1f).background(LocalLoopColors.current.raised, RoundedCornerShape(LoopLayout.controlRadius))
                        .padding(LoopLayout.segmentInset),
                    horizontalArrangement = Arrangement.SpaceEvenly,
                ) {
                    AppTabPill("In progress", !finished, { finished = false }, count = 7, segmented = true)
                    AppTabPill("Finished", finished, { finished = true }, count = 1, segmented = true)
                }
                AppTextButton({}) { Text("See all") }
            }
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(6.dp),
                verticalAlignment = Alignment.CenterVertically) {
                Text("All titles", Modifier.weight(1f), fontSize = 18.sp, fontWeight = FontWeight.Bold)
                LibraryFiltersChip(0, true, {})
                LibraryBrowseOptionsMenu(
                    "Last read", false, emptyList(), 176, false, { _, _ -> }, {}, {},
                    catalogCommand = true,
                )
            }
            AppDivider()
            Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(6.dp), Alignment.CenterVertically) {
                Text("Downloads", Modifier.weight(1f), fontWeight = FontWeight.Bold)
                DownloadsToolbarButton(DownloadsButtonState(1, 0.62f), {})
                DownloadsToolbarButton(DownloadsButtonState(2, null), {})
                DownloadsToolbarButton(DownloadsButtonState(hasFailed = true), {})
            }
        }
        rule.onNodeWithContentDescription("Downloads").assertWidthIsAtLeast(48.dp).performClick()
        rule.runOnIdle { assertTrue(opened) }
        rule.onNodeWithContentDescription("Downloads, 1 downloading").assert(hasStateDescription("62% complete"))
        rule.onNodeWithContentDescription("Downloads, a download failed").assertHasClickAction()
        rule.onNodeWithContentDescription("Downloaded").assertExists()
        rule.onNodeWithContentDescription("Read").assertExists()
        rule.onNodeWithContentDescription("Rated 5.0").assertExists()
        rule.onNodeWithContentDescription("More options").performClick()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
    }

    @Test
    fun actionsKit() {
        var opened = false
        panel("Actions", "actionsKit") {
            AppBookRow(
                title = "Glass Meridian",
                titleStyle = LoopType.title.copy(fontSize = 24.sp, lineHeight = 28.sp),
                cover = { SmallJacket(0, Modifier.width(62.dp)) },
                supporting = { Text("33% read · EPUB", color = LocalLoopColors.current.muted) },
                contentPadding = PaddingValues(0.dp),
            )
            Column {
                AppDivider()
                AppSettingsRow("Add to list", icon = AppIcons.ViewList, onClick = {}, horizontalInset = 0.dp)
                AppDivider()
                AppSettingsRow("Downloads", icon = AppIcons.Download, onClick = {}, horizontalInset = 0.dp)
                AppTextButton({}, colors = AppButtonDefaults.destructiveTextColors()) { Text("Remove from device") }
            }
            Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
                Text("Unavailable", fontSize = 19.sp, fontWeight = FontWeight.Bold)
                AppTonalButton({}, Modifier.fillMaxWidth(), enabled = false) { Text("Sync offline") }
            }
            Column {
                LoopPrimaryAction("Continue reading", AppIcons.ArrowForward, { opened = true })
                AppTextButton({}, Modifier.fillMaxWidth()) { Text("Book details") }
            }
        }
        rule.onNodeWithText("Sync offline").assertIsNotEnabled()
        rule.onNodeWithText("Continue reading").performScrollTo().performClick()
        rule.runOnIdle { assertTrue(opened) }
    }

    @Test
    fun choicesKit() {
        panel("Selections", "choicesKit") {
            var comics by remember { mutableStateOf(false) }
            Column {
                Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                    LoopViewTab("Books", !comics, { comics = false })
                    LoopViewTab("Comics", comics, { comics = true })
                }
                AppDivider()
            }
            Text("Layout", color = LocalLoopColors.current.muted)
            var layout by remember { mutableIntStateOf(0) }
            val icons = listOf(AppIcons.FormatSize, AppIcons.TabletAndroid, AppIcons.MenuBook)
            AppSegmentedRow(graphic = true) {
                listOf("Auto", "Single", "Spread").forEachIndexed { index, label ->
                    AppSegment(layout == index, { layout = index }, { Text(label) }, icon = { Icon(icons[index], null) })
                }
            }
            Text("Genres", fontSize = 20.sp, fontWeight = FontWeight.Bold)
            Column {
                listOf("Mystery", "Fantasy", "Historical").forEachIndexed { index, label ->
                    var checked by remember { mutableStateOf(index == 0) }
                    LoopMembershipRow(label, "", checked, { checked = it }, horizontalInset = 0.dp)
                }
                var keep by remember { mutableStateOf(true) }
                AppSettingsRow("Keep downloaded", supporting = "For offline reading",
                    trailing = { AppSwitch(keep, { keep = it }) }, horizontalInset = 0.dp)
            }
            LoopPrimaryAction("Done", AppIcons.Check, {})
        }
        rule.onNodeWithText("Mystery").assertIsOn()
        rule.onNodeWithText("Fantasy").performClick().assertIsOn()
        rule.onNodeWithText("Spread").performClick().assertIsSelected()
        rule.onNodeWithText("Comics").performClick().assertIsSelected()
    }

    @Test
    fun inputsKit() {
        panel("List details", "inputsKit") {
            var name by remember { mutableStateOf("") }
            var description by remember { mutableStateOf("") }
            var query by remember { mutableStateOf("") }
            AppTextField(name, { name = it }, Modifier.fillMaxWidth().testTag("name"),
                singleLine = true, label = { Text("List name") }, placeholder = { Text("Weekend reading") })
            AppTextField(description, { description = it }, Modifier.fillMaxWidth(), minLines = 2,
                label = { Text("Description") }, placeholder = { Text("Why these books belong together") })
            AppSearchField(query, { query = it }, "Filter by title", Modifier.testTag("query"))
            Column {
                panelBooks.forEachIndexed { index, (title, author) ->
                    key(index) {
                        var checked by remember { mutableStateOf(index == 0) }
                        if (title.contains(query, ignoreCase = true)) {
                            LoopMembershipRow(title, author, checked, { checked = it }, horizontalInset = 0.dp) {
                                SmallJacket(index, Modifier.width(44.dp))
                            }
                        }
                    }
                }
            }
            LoopPrimaryAction("Save changes", AppIcons.Check, {})
        }
        rule.onNodeWithText("Glass Meridian").assertIsOn()
        rule.onNodeWithTag("name").performTextInput("Stories")
        rule.onNodeWithTag("name").assertTextContains("Stories")
        rule.onNodeWithTag("query").performTextInput("Fog")
        rule.onNodeWithText("Glass Meridian").assertDoesNotExist()
        rule.onNodeWithText("A Field Guide to Fog").assertExists()
    }

    private fun panel(title: String, name: String, close: Boolean = true, content: @Composable ColumnScope.() -> Unit) {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                    Column(
                        Modifier.verticalScroll(rememberScrollState()).padding(18.dp),
                        verticalArrangement = Arrangement.spacedBy(14.dp),
                    ) {
                        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Text(title, Modifier.weight(1f), fontSize = 21.sp, fontWeight = FontWeight.ExtraBold)
                            if (close) LoopIconButton(AppIcons.Close, "Close", {}, iconSize = 18.dp)
                        }
                        content()
                    }
                }
            }
        }
        rule.onRoot().captureLoop(name)
    }
}

private val panelBooks = listOf(
    "Glass Meridian" to "J. R. Okafor",
    "The Salt Orchard" to "Ines Marlow",
    "A Field Guide to Fog" to "Mae Blake",
)

/** Optional Loop reference jackets. Clean test installs use the native generated covers. */
@Composable
private fun sampleArt(id: Int): (@Composable BoxScope.() -> Unit)? {
    val directory = LocalContext.current.cacheDir
    val bitmap = remember(id, directory) {
        val file = directory.resolve("loop-$id.jpg")
        if (file.isFile) BitmapFactory.decodeFile(file.path)?.asImageBitmap() else null
    } ?: return null
    return { Image(bitmap, null, Modifier.fillMaxSize(), contentScale = ContentScale.Crop) }
}

@Composable
private fun SmallJacket(index: Int, modifier: Modifier = Modifier) {
    val (title, author) = panelBooks[index]
    val book = loopLibraryBooks()[index].copy(title = title, bookMetadata = BookMetadata(author = author), format = FormatType.EPUB)
    val coverId = listOf(5, 3, 9)[index]
    LibraryCover(book, modifier = modifier.aspectRatio(2f / 3), emptyCoverContent = sampleArt(coverId))
}

@Composable
private fun MarkSample(label: String, modifier: Modifier = Modifier) {
    val book = loopLibraryBooks()[listOf("Downloaded", "Finished", "Selected", "Rated").indexOf(label).coerceAtLeast(0)]
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        val jacket = Modifier.fillMaxWidth().aspectRatio(2f / 3)
        if (label == "Loading") {
            Spacer(jacket.appSkeletonPulse().background(LocalLoopColors.current.soft, AppCoverShape.shape))
        } else {
            val coverId = when (label) {
                "Downloaded" -> 6
                "Finished" -> 31
                "Rated" -> 1
                else -> 5
            }
            LibraryCover(book, isDownloaded = label == "Downloaded", isRead = label == "Finished", modifier = jacket,
                emptyCoverContent = sampleArt(coverId),
                jacketOverlay = {
                    LibraryCoverMarks(book, rating = ratingBadgeState(10).takeIf { label == "Rated" },
                        selected = true.takeIf { label == "Selected" })
                    if (label != "Selected") {
                        LibraryItemMenuButton({}, Modifier.align(Alignment.TopEnd), LibraryItemMenuButtonStyle.GridOverlay)
                    }
                })
        }
        Box(Modifier.fillMaxWidth().height(9.dp), contentAlignment = Alignment.BottomCenter) {
            if (label == "Progress") AppProgressBar(0.45f, Modifier.fillMaxWidth(), height = 3.dp)
        }
        Text(label, fontSize = 14.sp, fontWeight = FontWeight.SemiBold)
    }
}
