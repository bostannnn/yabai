package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.LocalContentColor
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppEmptyStateBooks
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppWindowHeight
import com.example.unifiedreader.ui.components.AppWindowWidth
import com.example.unifiedreader.ui.components.LoopIconButton
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.appGutter
import com.example.unifiedreader.ui.components.currentAppWindowHeight
import com.example.unifiedreader.ui.components.currentAppWindowWidth
import com.example.unifiedreader.ui.theme.LocalLoopColors

/**
 * A book that can't open: a round Back and "Reader", the book, what happened, one way forward and
 * Back to library. Two columns from 840 dp, the book beside the words; one centred column under that.
 */
@Composable
internal fun ReaderRecovery(
    item: ReadableItem,
    title: String,
    reason: String,
    primary: ReaderRecoveryAction?,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
) {
    val beside = currentAppWindowWidth() == AppWindowWidth.Expanded
    val gutter = appGutter()
    CompositionLocalProvider(LocalContentColor provides LocalLoopColors.current.onBackground) {
        BoxWithConstraints(modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)) {
            Box(
                // As much room under the content as the head takes over it, so it sits in the middle.
                modifier = Modifier.fillMaxSize().verticalScroll(rememberScrollState()).heightIn(min = maxHeight)
                    .padding(horizontal = gutter, vertical = ReaderRecoveryDefaults.headHeight),
                contentAlignment = Alignment.Center,
            ) {
                if (beside) {
                    Row(
                        modifier = Modifier.testTag(ReaderErrorTag),
                        horizontalArrangement = Arrangement.spacedBy(AppLayout.sectionGap * 3),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                        val short = currentAppWindowHeight() == AppWindowHeight.Compact
                        ReaderRecoveryBook(
                            item, cover, if (short) ReaderRecoveryDefaults.cover else ReaderRecoveryDefaults.wideCover,
                            Modifier.width(ReaderRecoveryDefaults.bookColumn),
                        )
                        ReaderRecoveryWords(title, reason, primary, onBack, centred = false, Modifier.width(AppLayout.actionMaxWidth))
                    }
                } else {
                    Column(
                        modifier = Modifier.testTag(ReaderErrorTag).widthIn(max = AppLayout.actionMaxWidth),
                        horizontalAlignment = Alignment.CenterHorizontally,
                        verticalArrangement = Arrangement.spacedBy(AppLayout.sectionGap),
                    ) {
                        ReaderRecoveryBook(item, cover, ReaderRecoveryDefaults.cover)
                        ReaderRecoveryWords(title, reason, primary, onBack, centred = true, Modifier.fillMaxWidth())
                    }
                }
            }
            Row(
                modifier = Modifier.padding(horizontal = gutter, vertical = AppLayout.contentTop),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
            ) {
                LoopIconButton(LoopIcons.Left, "Back", onBack)
                Text("Reader", style = MaterialTheme.typography.titleMedium, fontWeight = FontWeight.Bold)
            }
        }
    }
}

@Composable
private fun ReaderRecoveryWords(
    title: String,
    reason: String,
    primary: ReaderRecoveryAction?,
    onBack: () -> Unit,
    centred: Boolean,
    modifier: Modifier = Modifier,
) {
    val align = if (centred) TextAlign.Center else TextAlign.Start
    Column(modifier, horizontalAlignment = if (centred) Alignment.CenterHorizontally else Alignment.Start) {
        val heading = MaterialTheme.typography.headlineMedium.copy(fontWeight = FontWeight.Bold)
        Text(
            text = title,
            style = if (centred) heading.copy(fontSize = 28.sp, lineHeight = 34.sp) else heading.copy(fontSize = 34.sp, lineHeight = 40.sp),
            textAlign = align,
            modifier = Modifier.semantics { heading() },
        )
        Text(
            text = reason,
            style = MaterialTheme.typography.bodyLarge.copy(fontSize = 15.sp, lineHeight = 22.sp),
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            textAlign = align,
            modifier = Modifier.padding(top = AppLayout.headingGap),
        )
        if (primary != null) {
            LoopPrimaryAction(
                primary.label, AppIcons.ArrowForward, primary.onClick,
                Modifier.padding(top = AppLayout.sectionGap), enabled = primary.enabled,
            )
        }
        // A text button's own inset would push the words off the column's edge.
        AppTextButton(
            onClick = onBack,
            modifier = Modifier.padding(top = AppLayout.headingGap),
            colors = AppButtonDefaults.textColors(LocalLoopColors.current.action),
            contentPadding = AppButtonDefaults.flushTextPadding,
        ) { Text("Back to library") }
    }
}

@Composable
private fun ReaderRecoveryBook(
    item: ReadableItem,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
    width: Dp,
    modifier: Modifier = Modifier,
) {
    Column(modifier, horizontalAlignment = Alignment.CenterHorizontally) {
        if (cover == null) AppEmptyStateBooks() else ReaderOpeningCover(item, cover, width)
        Text(
            text = item.libraryPrimaryText(),
            style = AppBookType.title(item.libraryPrimaryText()).copy(fontSize = 26.sp, lineHeight = 30.sp),
            textAlign = TextAlign.Center,
            modifier = Modifier.padding(top = AppLayout.gridGap),
        )
        Text(
            text = listOfNotNull(item.librarySecondaryText(), item.format.name).joinToString(" · "),
            style = MaterialTheme.typography.bodyMedium,
            textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurfaceVariant,
        )
    }
}

internal object ReaderRecoveryDefaults {
    val cover = 132.dp
    val wideCover = 184.dp
    val bookColumn = 280.dp
    val headHeight = 64.dp
}
