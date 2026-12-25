package com.example.unifiedreader.feature.reader.epub

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextOverflow
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.feature.reader.core.ReaderPanelSlot
import com.example.unifiedreader.feature.reader.core.rememberReaderPanelSlot
import com.example.unifiedreader.ui.components.AppIconButton
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.components.loopReaderBar
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.LoopType

/** Reader controls float over the page. A seek previews the target until release. */
@Composable
internal fun EpubReaderChrome(
    title: String,
    bookProgress: EpubBookProgress,
    currentHref: String?,
    currentProgress: Double,
    currentPage: Int,
    pageCount: Int,
    continuous: Boolean,
    onFinish: (() -> Unit)?,
    isTocOpen: Boolean,
    isPreferencesOpen: Boolean,
    onBack: () -> Unit,
    onTocClick: () -> Unit,
    onPreferencesClick: () -> Unit,
    onDismissPanels: () -> Unit,
    onProgressSelected: (Float) -> Unit,
    modifier: Modifier = Modifier,
    secondSpreadPage: Int? = null,
    isRightToLeft: Boolean = false,
    panels: @Composable BoxScope.(ReaderPanelSlot) -> Unit,
) {
    var preview by remember { mutableStateOf<Float?>(null) }
    val progress = preview?.toDouble() ?: if (continuous) currentProgress else
        epubDockProgress(currentProgress, epubLastVisiblePage(currentPage, pageCount, secondSpreadPage), pageCount)
    val page = preview?.let { bookProgress.continuousSeek(it)?.page } ?: currentPage
    val subtitle = remember(bookProgress, currentHref, progress, preview) {
        val entries = bookProgress.tocEntries
        val active = entries.activeEpubTocEntry(progress, currentHref.takeIf { preview == null })
        epubReaderSubtitle(active?.title, entries.epubTocChapterPosition(active)?.index)
    }
    EpubControlsFrame(
        modifier = modifier,
        contents = isTocOpen,
        preferences = isPreferencesOpen,
        onDismiss = onDismissPanels,
        header = { EpubHeader(title, subtitle, onBack, onPreferencesClick) },
        dock = {
            EpubDock(
                progress = progress,
                position = buildEpubDockPositionLabel(page, pageCount, secondSpreadPage.takeIf { preview == null && !continuous }),
                isRightToLeft = isRightToLeft,
                onPreview = { preview = it },
                onSeek = onProgressSelected,
                onContents = onTocClick,
                onFinish = onFinish,
            )
        },
        panels = panels,
    )
}

/** The chapter under the book's title. Its number is left out when the title already begins with one. */
internal fun epubReaderSubtitle(chapterTitle: String?, number: Int?): String? {
    val title = chapterTitle?.trim()?.takeIf(String::isNotEmpty)
    val numbered = title != null && EpubNumberedTitle.containsMatchIn(title)
    return listOfNotNull(number?.takeUnless { numbered }?.let { "Chapter $it" }, title)
        .joinToString(" · ").ifEmpty { null }
}

// "Chapter 5 · Salt", "Chapter Five", "5. Salt", "5 Salt"; a year or a name ("1984", "5th Avenue") is not a number.
private val EpubNumberedTitle = Regex("^(chapter\\b|\\d{1,3}(?=[.:)\\s—–-]|$))", RegexOption.IGNORE_CASE)

@Composable
private fun EpubControlsFrame(
    contents: Boolean,
    preferences: Boolean,
    onDismiss: () -> Unit,
    header: @Composable () -> Unit,
    dock: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    panels: @Composable BoxScope.(ReaderPanelSlot) -> Unit,
) {
    val phone = currentAppWindowWidth() == AppWindowWidth.Compact
    val top = if (phone) Reader.phoneTopInset else Reader.topInset
    val sides = Modifier.padding(horizontal = Reader.barMargin)
    BoxWithConstraints(modifier.fillMaxSize().windowInsetsPadding(WindowInsets.displayCutout)) {
        val short = maxHeight < AppWindowHeight.MediumMinDp.dp
        // Settings preview the page without the reader bars. Contents keeps
        // the position visible on a tablet when there's room for both.
        val hideDock = preferences || (contents && (phone || short))
        val slot = rememberReaderPanelSlot(
            sheetMaxHeight = epubPanelHeight(maxHeight, phone, preferences),
            bottomClearance = if (hideDock) 0.dp else Reader.dockInset + Reader.barHeight,
            wideInsets = if (short) Reader.shortPanelClearance else Reader.panelClearance,
            onDismissPanel = onDismiss,
        )
        if (!preferences && (!short || !contents)) {
            Box(sides.align(Alignment.TopCenter).padding(top = top)) { header() }
        }
        if (!hideDock) {
            Box(sides.align(Alignment.BottomCenter).padding(bottom = Reader.dockInset)) { dock() }
        }
        panels(slot)
    }
}

private const val ShortPanelFraction = 0.92f
private const val ReadingSettingsFraction = 0.61f
private const val ContentsFraction = 0.73f

/** The available height also determines when Contents can afford its cover header. */
internal fun epubPanelHeight(height: Dp, phone: Boolean, preferences: Boolean): Dp {
    val short = height < AppWindowHeight.MediumMinDp.dp
    if (phone) return height * when {
        short -> ShortPanelFraction
        preferences -> ReadingSettingsFraction
        else -> ContentsFraction
    }
    val space = if (short) Reader.shortPanelClearance else Reader.panelClearance
    return (height - space.calculateTopPadding() - space.calculateBottomPadding()).coerceAtLeast(0.dp)
}

@Composable
private fun EpubHeader(title: String, subtitle: String?, onBack: () -> Unit, onPreferences: () -> Unit) {
    val colors = LocalLoopColors.current
    Row(Modifier.epubGlassBar(), verticalAlignment = Alignment.CenterVertically) {
        EpubControlIcon(LoopIcons.Left, "Back to library", onBack)
        Column(
            modifier = Modifier.weight(1f).padding(horizontal = Reader.barGap),
            horizontalAlignment = Alignment.CenterHorizontally,
            verticalArrangement = Arrangement.spacedBy(2.dp),
        ) {
            Text(
                title, color = colors.onBackground, fontWeight = FontWeight(740), fontSize = 15.sp,
                lineHeight = 21.sp, letterSpacing = (-0.3).sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
            )
            if (subtitle != null) {
                Text(
                    subtitle, color = colors.muted, fontWeight = FontWeight(510), fontSize = 12.sp,
                    lineHeight = 17.sp, letterSpacing = (-0.3).sp, maxLines = 1, overflow = TextOverflow.Ellipsis,
                )
            }
        }
        AppIconButton(modifier = Modifier.size(44.dp), onClick = onPreferences) {
            Text(
                "Aa", fontFamily = LoopType.reader, fontWeight = FontWeight(650), fontSize = 22.sp,
                color = colors.action, modifier = Modifier.clearAndSetSemantics { contentDescription = "Reader preferences" },
            )
        }
    }
}

@Composable
internal fun Modifier.epubGlassBar(): Modifier =
    fillMaxWidth().heightIn(min = Reader.barHeight).loopReaderBar().padding(Reader.barPadding)

@Composable
internal fun EpubControlIcon(
    icon: ImageVector,
    label: String,
    onClick: () -> Unit,
    tint: Color = LocalLoopColors.current.onBackground,
) {
    AppIconButton(modifier = Modifier.size(44.dp).clip(CircleShape), onClick = onClick) {
        Icon(icon, contentDescription = label, tint = tint, modifier = Modifier.size(21.dp))
    }
}
