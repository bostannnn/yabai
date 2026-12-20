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
import com.example.unifiedreader.ui.components.LoopReadingProgressBar
import com.example.unifiedreader.ui.components.LoopCatalogCommands
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopOptionRow
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppToastHost
import com.example.unifiedreader.ui.components.AppToastMessage
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LocalAppToastState
import com.example.unifiedreader.core.model.LibrarySortMode
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.test.assertIsOff
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.size
import androidx.compose.ui.unit.Dp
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
import com.example.unifiedreader.ui.components.LoopSecondaryAction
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
            Row(
                Modifier.fillMaxWidth().height(62.dp),
                horizontalArrangement = Arrangement.spacedBy(6.dp, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                LoopIconButton(LoopIcons.HideShelves, "Hide shelves", {}, surfaceSize = 42.dp)
                LoopIconButton(LoopIcons.ToolbarSearch, "Search", {}, style = LoopIconStyle.Plain)
                DownloadsToolbarButton(DownloadsButtonState(), { opened = true }, Modifier.testTag("toolbar-downloads"))
                LibraryTopBarMoreMenu(onImportFile = {})
                LoopIconButton(LoopIcons.Close, "Close", {}, iconSize = 17.dp, surfaceSize = 36.dp)
            }
            Gap(24.dp)
            listOf("Downloaded", "Finished", "Selected", "Rated", "Progress", "Loading").chunked(3).forEachIndexed { index, labels ->
                if (index > 0) Gap(22.dp)
                Row(Modifier.fillMaxWidth(), Arrangement.spacedBy(16.dp)) {
                    labels.forEach { label -> MarkSample(label, Modifier.weight(1f)) }
                }
            }
            Gap(24.dp)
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
            Gap(12.dp)
            Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                Text("All titles", fontSize = 21.sp, letterSpacing = (-0.8).sp, fontWeight = FontWeight.ExtraBold)
                Text(" 36", Modifier.weight(1f), fontSize = 14.sp)
                LoopCatalogCommands(filter = { LibraryFiltersChip(0, true, {}) }) {
                    LibraryBrowseOptionsMenu(
                        "Last read", false, emptyList(), 176, false, { _, _ -> }, {}, {},
                        catalogCommand = true, sortMode = LibrarySortMode.LAST_READ,
                    )
                }
            }
            Gap(4.dp)
            DownloadSamples()
        }
        rule.onNodeWithTag("toolbar-downloads").assertWidthIsAtLeast(48.dp).performClick()
        rule.runOnIdle { assertTrue(opened) }
        rule.onNodeWithContentDescription("Downloads, 1 downloading").assert(hasStateDescription("62% complete"))
        rule.onNodeWithContentDescription("Downloads, a download failed").assertHasClickAction()
        rule.onNodeWithContentDescription("Downloaded").assertExists()
        rule.onNodeWithContentDescription("Read").assertExists()
        rule.onNodeWithContentDescription("Read, Rated 5.0").assertExists()
        rule.onNodeWithContentDescription("More options").performClick()
        rule.onNodeWithText("Import a file").assertIsDisplayed()
    }

    @Test
    fun actionsKit() {
        var opened = false
        panel("Actions", "actionsKit") {
            Gap(12.dp)
            AppBookRow(
                title = "Glass Meridian",
                titleStyle = LoopType.title.copy(fontSize = 28.sp, lineHeight = 29.sp, fontWeight = FontWeight(560)),
                cover = { SmallJacket(0, Modifier.width(63.dp)) },
                supporting = { Text("33% read · EPUB", color = LocalLoopColors.current.muted) },
                contentPadding = PaddingValues(0.dp),
            )
            Gap(20.dp)
            AppDivider()
            LoopOptionRow("Add to list", LoopIcons.List, {})
            AppDivider()
            LoopOptionRow("Downloads", LoopIcons.Download, {})
            AppTextButton({}, colors = AppButtonDefaults.destructiveTextColors(), contentPadding = PaddingValues(0.dp)) {
                Text("Remove from device")
            }
            Gap(19.dp)
            Text("Unavailable", fontSize = 19.sp, lineHeight = 25.sp, fontWeight = FontWeight.Bold)
            Gap(7.dp)
            AppTonalButton({}, Modifier.fillMaxWidth(), enabled = false) { Text("Sync offline") }
            Gap(47.dp)
            LoopPrimaryAction("Continue reading", LoopIcons.Next, { opened = true })
            LoopSecondaryAction("Book details", {})
        }
        rule.onNodeWithText("Sync offline").assertIsNotEnabled()
        rule.onNodeWithText("Continue reading").performScrollTo().performClick()
        rule.runOnIdle { assertTrue(opened) }
    }

    @Test
    fun choicesKit() {
        panel("Selections", "choicesKit") {
            Gap(10.dp)
            var comics by remember { mutableStateOf(false) }
            Column {
                Row(horizontalArrangement = Arrangement.spacedBy(20.dp)) {
                    LoopViewTab("Books", !comics, { comics = false })
                    LoopViewTab("Comics", comics, { comics = true })
                }
                AppDivider()
            }
            Gap(18.dp)
            Text("Layout", color = LocalLoopColors.current.muted, lineHeight = 25.sp)
            Gap(8.dp)
            var layout by remember { mutableIntStateOf(0) }
            val icons = listOf(LoopIcons.AutoY, LoopIcons.SingleY, LoopIcons.SpreadY)
            AppSegmentedRow(graphic = true) {
                listOf("Auto", "Single", "Spread").forEachIndexed { index, label ->
                    AppSegment(
                        layout == index, { layout = index }, { Text(label) },
                        icon = { Icon(icons[index], null, Modifier.size(19.dp)) },
                    )
                }
            }
            Gap(24.dp)
            Text("Genres", fontSize = 20.sp, lineHeight = 25.sp, fontWeight = FontWeight.Bold)
            Gap(7.dp)
            Column {
                listOf("Mystery", "Fantasy", "Historical").forEachIndexed { index, label ->
                    var checked by remember { mutableStateOf(index == 0) }
                    LoopMembershipRow(label, "", checked, { checked = it }, horizontalInset = 0.dp)
                }
                var keep by remember { mutableStateOf(true) }
                AppSettingsRow("Keep downloaded", supporting = "For offline reading",
                    trailing = { AppSwitch(keep, { keep = it }, Modifier.testTag("keep")) },
                    horizontalInset = 0.dp, modifier = Modifier.heightIn(min = 69.dp))
            }
            Gap(47.dp)
            LoopPrimaryAction("Done", LoopIcons.Check, {})
        }
        rule.onNodeWithText("Mystery").assertIsOn()
        rule.onNodeWithText("Spread").performClick().assertIsSelected()
        rule.onNodeWithText("Comics").performClick().assertIsSelected()
        rule.onNodeWithTag("keep").assertIsOn().performClick().assertIsOff()
        rule.onRoot().captureLoop("choicesChanged")
        rule.onNodeWithText("Fantasy").performClick().assertIsOn()
    }

    @Test
    fun inputsKit() {
        panel("List details", "inputsKit") {
            var name by remember { mutableStateOf("") }
            var description by remember { mutableStateOf("") }
            var query by remember { mutableStateOf("") }
            Gap(18.dp)
            AppTextField(name, { name = it }, Modifier.fillMaxWidth().testTag("name"),
                singleLine = true, label = { Text("List name") }, placeholder = { Text("Weekend reading") })
            Gap(18.dp)
            AppTextField(description, { description = it }, Modifier.fillMaxWidth().testTag("description"), minLines = 2,
                label = { Text("Description") }, placeholder = { Text("Why these books belong together") })
            Gap(18.dp)
            AppSearchField(query, { query = it }, "Filter by title", Modifier.testTag("query"))
            Gap(16.dp)
            Column {
                panelBooks.forEachIndexed { index, (title, author) ->
                    key(index) {
                        var checked by remember { mutableStateOf(index == 0) }
                        if (title.contains(query, ignoreCase = true)) {
                            LoopMembershipRow(
                                title, author, checked, { checked = it }, horizontalInset = 0.dp,
                                modifier = Modifier.heightIn(min = 86.dp),
                            ) {
                                SmallJacket(index, Modifier.width(44.dp))
                            }
                        }
                    }
                }
            }
            Gap(45.dp)
            LoopPrimaryAction("Save changes", LoopIcons.Check, {})
        }
        rule.onNodeWithText("Glass Meridian").assertIsOn()
        rule.onNodeWithTag("name").performTextInput("Weekend reading")
        rule.onNodeWithTag("name").assertTextContains("Weekend reading")
        rule.onNodeWithTag("description").performTextInput("Read on the train.")
        rule.onNodeWithTag("query").performTextInput("Glass")
        rule.onNodeWithText("Glass Meridian").assertExists()
        rule.onNodeWithText("A Field Guide to Fog").assertDoesNotExist()
        rule.onRoot().captureLoop("inputsFilled")
        rule.onNodeWithContentDescription("Clear search").performClick()
        rule.onNodeWithText("A Field Guide to Fog").assertExists()
    }

    @Test
    fun feedback() {
        val toast = AppToastState()
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                CompositionLocalProvider(LocalAppToastState provides toast) {
                    val colors = LocalLoopColors.current
                    Surface(Modifier.fillMaxSize(), color = colors.background, contentColor = colors.onBackground) {
                        Column(Modifier.padding(22.dp), verticalArrangement = Arrangement.spacedBy(18.dp)) {
                            AppPanelHeader("List details", onClose = {})
                            AppTextField("", {}, Modifier.fillMaxWidth(), singleLine = true, isError = true,
                                label = { Text("List name") }, supportingText = { Text("Enter a list name") })
                            AppTextField("Read on the train.", {}, Modifier.fillMaxWidth(), enabled = false,
                                minLines = 2, label = { Text("Description") })
                            AppSearchField("Glass", {}, "Filter by title")
                            LoopPrimaryAction("Save changes", LoopIcons.Check, {}, enabled = false)
                        }
                        AppToastHost(bottomPadding = 110.dp)
                    }
                }
            }
        }
        rule.runOnIdle { toast.show(AppToastMessage("Library up to date")) }
        rule.mainClock.advanceTimeBy(600)
        rule.onNodeWithText("Library up to date").assertIsDisplayed()
        rule.onNodeWithText("Save changes").assertIsNotEnabled()
        rule.onRoot().captureLoop("feedback")
    }

    private fun panel(title: String, name: String, close: Boolean = true, content: @Composable ColumnScope.() -> Unit) {
        rule.setContent {
            UnifiedReaderTheme(ThemeMode.Graphite) {
                val colors = LocalLoopColors.current
                // Isolate the controls on a neutral backdrop. The Library exercises real dialog windows.
                Box(
                    Modifier.fillMaxSize().background(if (close) colors.raised else colors.background),
                    contentAlignment = if (close) Alignment.BottomCenter else Alignment.TopCenter,
                ) {
                    Surface(
                        Modifier.fillMaxWidth(), color = colors.background, contentColor = colors.onBackground,
                        shape = RoundedCornerShape(topStart = 34.dp, topEnd = 34.dp),
                    ) {
                        Column(Modifier.verticalScroll(rememberScrollState())) {
                            if (close) {
                                Box(Modifier.fillMaxWidth().height(13.dp), contentAlignment = Alignment.Center) {
                                    Spacer(Modifier.size(38.dp, 4.dp).background(colors.hair, RoundedCornerShape(2.dp)))
                                }
                                AppPanelHeader(title, onClose = {})
                                Column(Modifier.padding(horizontal = 22.dp)) { content() }
                                Gap(24.dp)
                            } else {
                                Column(Modifier.padding(horizontal = 18.dp)) {
                                    Gap(38.dp)
                                    Box(Modifier.height(62.dp), contentAlignment = Alignment.CenterStart) {
                                        Text(title, fontSize = 21.sp, letterSpacing = (-0.8).sp, fontWeight = FontWeight.ExtraBold)
                                    }
                                    content()
                                }
                            }
                        }
                    }
                }
            }
        }
        rule.onRoot().captureLoop(name)
    }
}

@Composable
private fun Gap(space: Dp) {
    Spacer(Modifier.height(space))
}

@Composable
private fun DownloadSamples() {
    val queues = listOf(
        "Idle" to DownloadsButtonState(),
        "Active" to DownloadsButtonState(1, 0.62f),
        "Unknown" to DownloadsButtonState(2, null),
        "Failed" to DownloadsButtonState(hasFailed = true),
        "Mixed" to DownloadsButtonState(3, 0.4f, true),
    )
    Row(Modifier.fillMaxWidth()) {
        queues.forEach { (label, state) ->
            Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                DownloadsToolbarButton(state, {})
                Text(label, fontSize = 11.sp, lineHeight = 16.sp, fontWeight = FontWeight.SemiBold)
            }
        }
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
                        selected = true.takeIf { label == "Selected" }, read = label == "Rated")
                    if (label != "Selected") {
                        LibraryItemMenuButton({}, Modifier.align(Alignment.TopEnd), LibraryItemMenuButtonStyle.GridOverlay)
                    }
                })
        }
        Box(Modifier.fillMaxWidth().height(9.dp), contentAlignment = Alignment.BottomCenter) {
            if (label == "Progress") LoopReadingProgressBar(0.33f, Modifier.fillMaxWidth())
        }
        Text(label, fontSize = 14.sp, lineHeight = 19.sp, fontWeight = FontWeight.SemiBold)
    }
}
