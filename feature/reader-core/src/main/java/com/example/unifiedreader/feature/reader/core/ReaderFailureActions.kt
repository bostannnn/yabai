package com.example.unifiedreader.feature.reader.core

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.MaterialTheme
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.window.DialogProperties
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppDialogHost
import kotlinx.coroutines.CoroutineScope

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
    AppDialogHost(
        onDismissRequest = onBack,
        properties = DialogProperties(usePlatformDefaultWidth = false, decorFitsSystemWindows = false),
    ) {
        Box(modifier.fillMaxSize().background(MaterialTheme.colorScheme.background)) {
            val action = if (failure is ReaderOpenFailure.ServerNotConnected) ReaderErrorAction.Reconnect else ReaderErrorAction.TryAgain
            ReaderRecovery(
                item = item,
                title = failure.title(),
                reason = failure.reason(),
                primary = ReaderRecoveryAction(if (retrying) "Opening…" else action.label, enabled = !retrying, onClick = onPrimary),
                onBack = onBack,
                cover = cover,
            )
        }
    }
}

@Composable
internal fun ReaderFailureActions(
    state: ReaderOpeningState,
    item: ReadableItem,
    failure: ReaderOpenFailure,
    downloadAgain: ReaderDownloadAgain?,
    replacement: ReaderReplacement,
    back: () -> Unit,
    navigationActions: ReaderNavigationActions,
    scope: CoroutineScope,
    cover: (@Composable (ReadableItem, Modifier) -> Unit)?,
) {
    val canDownloadAgain = downloadAgain?.canStart(item, failure) == true
    val actions = readerErrorActions(
        failure = failure,
        canRetry = state.retry != null,
        canDownloadAgain = canDownloadAgain,
        canReconnect = navigationActions.onReconnect != null,
    )
    val chooseFile = navigationActions.onChooseFile?.takeIf { failure.canChooseFile(item.sourceType) }
    val downloaded = ReaderErrorAction.DownloadAgain in actions
    val primary = when (val action = actions.firstOrNull()) {
        null -> chooseFile?.let { choose ->
            ReaderRecoveryAction(if (failure == ReaderOpenFailure.LocalFileGone) "Import again" else "Choose another file") {
                back()
                choose()
            }
        }
        ReaderErrorAction.TryAgain -> ReaderRecoveryAction(action.label) { state.retry?.invoke() }
        ReaderErrorAction.Reconnect -> ReaderRecoveryAction(action.label) { navigationActions.onReconnect?.invoke() }
        ReaderErrorAction.DownloadAgain -> ReaderRecoveryAction(action.label) {
            if (downloadAgain != null) {
                replacement.start(scope, { downloadAgain.start(item) }) { state.retry?.invoke() }
            }
        }
    }
    ReaderRecovery(
        item = item,
        title = failure.title(downloaded),
        reason = failure.reason(downloaded),
        primary = primary,
        onBack = back,
        cover = cover,
    )
}
