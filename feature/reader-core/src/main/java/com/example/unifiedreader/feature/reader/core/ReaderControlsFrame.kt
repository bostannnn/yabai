package com.example.unifiedreader.feature.reader.core

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.BoxScope
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.displayCutout
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopReaderDefaults as Reader
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.AppMotion

/** Leave the bars in place wherever a panel can open clear of them. */
@Composable
fun ReaderControlsFrame(
    panel: ReaderPanelKind,
    onDismissPanel: () -> Unit,
    header: @Composable () -> Unit,
    dock: @Composable () -> Unit,
    modifier: Modifier = Modifier,
    panels: @Composable BoxScope.(ReaderPanelSlot) -> Unit,
) {
    val preferences = panel == ReaderPanelKind.Settings
    val contents = panel == ReaderPanelKind.Pages
    val density = LocalDensity.current
    var dockHeight by remember(density) { mutableStateOf(Reader.barHeight) }
    val phone = currentAppWindowWidth() == AppWindowWidth.Compact
    val top = if (phone) Reader.phoneTopInset else Reader.topInset
    val sides = Modifier.padding(horizontal = Reader.barMargin)
    BoxWithConstraints(modifier.fillMaxSize().windowInsetsPadding(WindowInsets.displayCutout)) {
        val short = maxHeight < AppWindowHeight.MediumMinDp.dp
        // Settings preview the page without the reader bars. Contents keeps
        // the position visible on a tablet when there's room for both.
        val hideDock = preferences || (contents && (phone || short))
        val slot = rememberReaderPanelSlot(
            sheetMaxHeight = readerPanelHeight(maxHeight, phone, preferences),
            bottomClearance = if (hideDock) 0.dp else Reader.dockInset + dockHeight,
            wideInsets = if (short) Reader.shortPanelClearance else Reader.panelClearance,
            onDismissPanel = onDismissPanel,
        )
        AnimatedVisibility(
            visible = !preferences && (!short || !contents),
            modifier = sides.align(Alignment.TopCenter).padding(top = top),
            enter = fadeIn(AppMotion.effects()),
            exit = fadeOut(AppMotion.effects()),
        ) { header() }
        AnimatedVisibility(
            visible = !hideDock,
            modifier = sides.align(Alignment.BottomCenter).padding(bottom = Reader.dockInset)
                .onSizeChanged { dockHeight = with(density) { it.height.toDp() } },
            enter = fadeIn(AppMotion.effects()),
            exit = fadeOut(AppMotion.effects()),
        ) { dock() }
        panels(slot)
    }
}

private const val ShortPanelFraction = 0.92f
internal const val ReadingSettingsFraction = 0.61f
private const val ContentsFraction = 0.73f

/** The available height also determines when Contents can afford its cover header. */
fun readerPanelHeight(height: Dp, phone: Boolean, preferences: Boolean): Dp {
    val short = height < AppWindowHeight.MediumMinDp.dp
    if (phone) return height * when {
        short -> ShortPanelFraction
        preferences -> ReadingSettingsFraction
        else -> ContentsFraction
    }
    val space = if (short) Reader.shortPanelClearance else Reader.panelClearance
    return (height - space.calculateTopPadding() - space.calculateBottomPadding()).coerceAtLeast(0.dp)
}
