package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.WindowInsets
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawing
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.windowInsetsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.DialogProperties
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.libraryPrimaryText
import com.example.unifiedreader.core.model.librarySecondaryText
import com.example.unifiedreader.ui.components.AppBookType
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppDialogHost
import com.example.unifiedreader.ui.components.AppEmptyState
import com.example.unifiedreader.ui.components.AppEmptyStateBooks
import com.example.unifiedreader.ui.components.AppEmptyStateDefaults
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.theme.LocalLoopColors
import com.example.unifiedreader.ui.theme.ReaderPageColors

/** Remote files can fail before ReaderHost has a document to display. */
@Composable
fun ReaderPreOpenRecovery(
    item: ReadableItem,
    failure: ReaderOpenFailure,
    retrying: Boolean,
    onPrimary: () -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)? = null,
) {
    val colors = appReaderPageColors()
    AppDialogHost(
        onDismissRequest = onBack,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        Box(modifier.fillMaxSize().background(colors.page)) {
            ReaderErrorContent(
                colors = colors,
                failure = failure,
                actions = listOf(ReaderErrorAction.TryAgain),
                onAction = { onPrimary() },
                onBack = onBack,
                onChooseFile = null,
                retryLabel = if (failure is ReaderOpenFailure.ServerNotConnected) "Reconnect" else "Try again",
                retrying = retrying,
                drawing = { ReaderFailureBook(item, cover) },
            )
            ReaderTopBar(
                title = "Reader",
                subtitle = null,
                onBack = onBack,
                modifier = Modifier.windowInsetsPadding(WindowInsets.safeDrawing).padding(ReaderChromeDefaults.inset),
            )
        }
    }
}

@Composable
private fun ReaderErrorContent(
    colors: ReaderPageColors,
    failure: ReaderOpenFailure,
    actions: List<ReaderErrorAction>,
    onAction: (ReaderErrorAction) -> Unit,
    onBack: () -> Unit,
    onChooseFile: (() -> Unit)?,
    retryLabel: String = "Try again",
    retrying: Boolean = false,
    drawing: @Composable () -> Unit,
) {
    Box(
        modifier = Modifier.fillMaxSize().windowInsetsPadding(WindowInsets.safeDrawing)
            .padding(top = ReaderChromeDefaults.barHeight + ReaderChromeDefaults.inset * 2)
            .verticalScroll(rememberScrollState()),
    ) {
        // The kit's empty state, in the page's colours.
        MaterialTheme(
            colorScheme = MaterialTheme.colorScheme.copy(
                background = colors.page,
                onSurface = colors.text,
                onSurfaceVariant = colors.text.copy(alpha = 0.72f),
            ),
            typography = MaterialTheme.typography,
            shapes = MaterialTheme.shapes,
        ) {
            val downloaded = ReaderErrorAction.DownloadAgain in actions
            AppEmptyState(
                title = failure.title(downloaded),
                body = failure.reason(downloaded),
                drawing = drawing,
                actions = { ReaderRecoveryButtons(failure, actions, onAction, onBack, onChooseFile, retryLabel, retrying) },
                modifier = Modifier
                    .align(Alignment.Center)
                    .testTag(ReaderErrorTag),
            )
        }
    }
}

@Composable
private fun ReaderRecoveryButtons(
    failure: ReaderOpenFailure,
    actions: List<ReaderErrorAction>,
    onAction: (ReaderErrorAction) -> Unit,
    onBack: () -> Unit,
    onChooseFile: (() -> Unit)?,
    retryLabel: String,
    retrying: Boolean,
) {
    val accent = LocalLoopColors.current
    val buttonColors = AppButtonDefaults.filledColors(containerColor = accent.action, contentColor = accent.onAction)
    Column(
        modifier = Modifier.widthIn(max = AppEmptyStateDefaults.bodyMaxWidth).fillMaxWidth(),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (onChooseFile != null) {
            AppButton(onClick = { onBack(); onChooseFile() }, modifier = Modifier.fillMaxWidth(), colors = buttonColors) {
                ReaderActionLabel(if (failure == ReaderOpenFailure.LocalFileGone) "Import again" else "Choose another file")
            }
        }
        actions.forEach { action ->
            AppButton(onClick = { onAction(action) }, enabled = !retrying, modifier = Modifier.fillMaxWidth(), colors = buttonColors) {
                val label = if (action == ReaderErrorAction.TryAgain) retryLabel else "Download again"
                ReaderActionLabel(if (retrying) "Opening…" else label)
            }
        }
        AppTextButton(
            onClick = onBack,
            colors = AppButtonDefaults.textColors(contentColor = MaterialTheme.colorScheme.onSurface),
        ) { Text("Back to library") }
    }
}

@Composable
private fun ReaderActionLabel(title: String) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Text(title, modifier = Modifier.weight(1f, fill = false), textAlign = TextAlign.Center)
        Icon(AppIcons.ArrowForward, null, Modifier.padding(start = AppLayout.headingGap).size(20.dp))
    }
}

@Composable
private fun ReaderFailureBook(item: ReadableItem, cover: (@Composable (ReadableItem, Modifier) -> Unit)?) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        if (cover == null) AppEmptyStateBooks() else ReaderOpeningCover(item, cover)
        Text(
            text = item.libraryPrimaryText(),
            style = AppBookType.title(item.libraryPrimaryText()).copy(fontSize = 26.sp, lineHeight = 30.sp),
            textAlign = TextAlign.Center,
            color = MaterialTheme.colorScheme.onSurface,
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

@Composable
internal fun ReaderFailureActions(
    state: ReaderOpeningState,
    item: ReadableItem,
    colors: ReaderPageColors,
    failure: ReaderOpenFailure,
    downloadAgain: ReaderDownloadAgain?,
    replacement: ReaderReplacement,
    back: () -> Unit,
    onChooseFile: (() -> Unit)?,
    scope: kotlinx.coroutines.CoroutineScope,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
) {
    ReaderErrorContent(
        colors = colors,
        failure = failure,
        actions = readerErrorActions(
            failure = failure,
            canRetry = state.retry != null,
            canDownloadAgain = downloadAgain?.canStart(item, failure) == true,
        ),
        onAction = { action ->
            when (action) {
                ReaderErrorAction.TryAgain -> state.retry?.invoke()
                ReaderErrorAction.DownloadAgain -> if (downloadAgain != null) {
                    replacement.start(scope, { downloadAgain.start(item) }) { state.retry?.invoke() }
                }
            }
        },
        onBack = back,
        onChooseFile = onChooseFile?.takeIf { failure.canChooseFile(item.sourceType) },
        drawing = { ReaderFailureBook(item, cover) },
    )
}
