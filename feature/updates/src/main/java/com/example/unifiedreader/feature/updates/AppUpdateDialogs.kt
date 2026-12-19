package com.example.unifiedreader.feature.updates

import com.example.unifiedreader.ui.theme.LocalLoopColors
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopStatusHeading
import com.example.unifiedreader.ui.components.LoopProgress
import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppProgressBar
import kotlin.math.roundToInt

/** The open updater dialog, if any. The app keeps it out of the readers. */
@Composable
fun AppUpdateDialogs(
    state: AppUpdateState,
    actions: AppUpdateActions,
) {
    when (state.dialog) {
        AppUpdateDialog.None -> Unit
        AppUpdateDialog.Update -> UpdateDialog(state = state, actions = actions)
        AppUpdateDialog.InstallPermission -> UpdateDialogCard(
            state = state,
            title = "Installer permission",
            onDismissRequest = actions.onCloseDialog,
            dismiss = AppUpdateButton("Not now", AppUpdateAction.Close),
            confirm = AppUpdateButton("Open settings", AppUpdateAction.Install, filled = true),
            onAction = { action ->
                if (action == AppUpdateAction.Install) actions.onOpenInstallSettings() else actions.onCloseDialog()
            },
        ) {
            DialogBody(
                buildAnnotatedString {
                    append("To let Yabai install updates, open Android settings and turn on ")
                    withStyle(SpanStyle(fontWeight = FontWeight.SemiBold, color = MaterialTheme.colorScheme.onSurface)) {
                        append("Allow from this source")
                    }
                    append(", then come back with Back.")
                },
            )
        }
        AppUpdateDialog.WhatsNew -> {
            val release = state.currentRelease ?: return
            UpdateDialogCard(
                state = state,
                title = "What's new",
                onDismissRequest = actions.onCloseDialog,
                dismiss = AppUpdateButton("Done", AppUpdateAction.Close),
                confirm = null,
                onAction = { actions.onCloseDialog() },
            ) {
                ReleaseNotes(
                    release = release,
                    heading = "Release notes",
                    lines = release.notes.size,
                    onOpenReleasePage = actions.onOpenReleasePage,
                )
            }
        }
    }
}

@Composable
private fun UpdateDialog(
    state: AppUpdateState,
    actions: AppUpdateActions,
) {
    val onAction: (AppUpdateAction) -> Unit = { action -> actions.perform(action, state) }
    when (val status = state.status) {
        is AppUpdateStatus.Available -> UpdateDialogCard(
            state = state,
            title = "Update available",
            subtitle = "${formatUpdateSize(status.release.apk.sizeBytes)} · Android · Installed ${state.currentVersion}",
            // Tapping outside is Later: the offer waits for the next version, Settings keeps it.
            onDismissRequest = actions.onLater,
            dismiss = AppUpdateButton("Later", AppUpdateAction.Later),
            confirm = AppUpdateButton("Download", AppUpdateAction.Download, filled = true),
            onAction = onAction,
        ) {
            ReleaseNotes(
                release = status.release,
                lines = OFFER_NOTE_LINES,
                onOpenReleasePage = actions.onOpenReleasePage,
            )
        }
        is AppUpdateStatus.Downloading -> UpdateDialogCard(
            state = state,
            title = "Downloading",
            onDismissRequest = actions.onCloseDialog,
            dismiss = AppUpdateButton("Cancel", AppUpdateAction.CancelDownload),
            secondDismiss = AppUpdateButton("Hide", AppUpdateAction.Close),
            confirm = null,
            onAction = onAction,
        ) {
            DownloadProgress(status)
        }
        is AppUpdateStatus.Downloaded -> UpdateDialogCard(
            state = state,
            title = "Ready to install",
            subtitle = "Verified · ${formatUpdateSize(status.release.apk.sizeBytes)}",
            onDismissRequest = actions.onCloseDialog,
            dismiss = AppUpdateButton("Later", AppUpdateAction.Close),
            confirm = AppUpdateButton("Install", AppUpdateAction.Install, filled = true),
            onAction = onAction,
        ) {
            DialogBody("Android will close Yabai during installation. Your library, journal and reading positions stay.")
        }
        is AppUpdateStatus.Installing -> UpdateDialogCard(
            state = state,
            title = "Installing",
            onDismissRequest = actions.onCloseDialog,
            dismiss = AppUpdateButton("Close", AppUpdateAction.Close),
            confirm = null,
            onAction = onAction,
        ) {
            DialogBody("Waiting for Android’s installer. Yabai will close during installation.")
        }
        is AppUpdateStatus.Failed -> {
            val copy = failureCopy(status.failure, state.currentVersion)
            UpdateDialogCard(
                state = state,
                title = copy.title,
                onDismissRequest = actions.onCloseDialog,
                dismiss = copy.dismiss,
                confirm = copy.confirm,
                onAction = onAction,
            ) {
                DialogBody(copy.body)
                val failure = status.failure
                if (failure is AppUpdateFailure.DownloadFailed && failure.totalBytes > 0 && failure.downloadedBytes > 0) {
                    LoopProgress((failure.downloadedBytes.toFloat() / failure.totalBytes).coerceIn(0f, 1f), Modifier.fillMaxWidth())
                }
            }
        }
        AppUpdateStatus.UpToDate -> UpdateDialogCard(
            state = state,
            title = "Up to date",
            onDismissRequest = actions.onCloseDialog,
            dismiss = AppUpdateButton("Done", AppUpdateAction.Close),
            confirm = null,
            onAction = onAction,
        ) {
            DialogBody("No newer release found.")
        }
        AppUpdateStatus.Idle, AppUpdateStatus.Checking -> Unit
    }
}

@Composable
private fun UpdateDialogCard(
    state: AppUpdateState,
    title: String,
    onDismissRequest: () -> Unit,
    dismiss: AppUpdateButton,
    confirm: AppUpdateButton?,
    onAction: (AppUpdateAction) -> Unit,
    subtitle: String? = null,
    secondDismiss: AppUpdateButton? = null,
    content: @Composable () -> Unit,
) {
    LoopDetailSheet(onDismissRequest) {
        AppPanelHeader(title = "App update", onClose = { this.dismiss() })
        Column(
            modifier = Modifier.fillMaxWidth().weight(1f, fill = false)
                .verticalScroll(rememberScrollState()).padding(horizontal = AppLayout.inset),
            verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap),
        ) {
            UpdateVersionLabel(state)
            LoopStatusHeading(title)
            subtitle?.let { DialogBody(it) }
            content()
        }
        Column(
            modifier = Modifier.fillMaxWidth().padding(AppLayout.inset),
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            // Refused packages have no safe in-app retry. Keep the release link as a secondary option.
            val link = confirm?.action == AppUpdateAction.OpenReleasePage
            val primary = if (link || confirm == null) dismiss else confirm
            val done = state.dialog == AppUpdateDialog.WhatsNew || state.status == AppUpdateStatus.UpToDate
            LoopPrimaryAction(primary.label, if (done) AppIcons.Check else AppIcons.ArrowForward, onClick = { onAction(primary.action) })
            val secondary = when {
                link -> confirm
                confirm == null -> secondDismiss
                state.status is AppUpdateStatus.Failed && dismiss.action == AppUpdateAction.Close -> null
                else -> dismiss
            }
            secondary?.let { button ->
                AppTextButton(onClick = { onAction(button.action) }) { Text(button.label) }
            }
        }
    }
}

@Composable
private fun UpdateVersionLabel(state: AppUpdateState) {
    val notes = state.dialog == AppUpdateDialog.WhatsNew
    val version = if (notes) state.currentRelease?.version else state.newerRelease?.version
    val failed = state.dialog == AppUpdateDialog.Update && state.status is AppUpdateStatus.Failed
    val color = if (failed) LocalLoopColors.current.alert else LocalLoopColors.current.action
    val icon = when {
        failed -> AppIcons.Refresh
        notes || state.status == AppUpdateStatus.UpToDate -> AppIcons.Check
        state.dialog == AppUpdateDialog.Update && state.status is AppUpdateStatus.Downloaded -> AppIcons.Check
        else -> AppIcons.Download
    }
    Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
        Icon(icon, contentDescription = null, modifier = Modifier.size(18.dp), tint = color)
        Text("Yabai ${version ?: state.currentVersion}", style = MaterialTheme.typography.labelLarge, color = color)
    }
}

@Composable
private fun DialogBody(text: String) {
    DialogBody(buildAnnotatedString { append(text) })
}

@Composable
private fun DialogBody(text: AnnotatedString) {
    Text(
        text = text,
        style = MaterialTheme.typography.bodyMedium.copy(fontSize = 14.sp, lineHeight = 20.sp),
        color = MaterialTheme.colorScheme.onSurfaceVariant,
    )
}

/** The first [lines] notes as bullets, then a link to the rest on GitHub. */
@Composable
private fun ReleaseNotes(
    release: AppRelease,
    lines: Int,
    heading: String = "What's new",
    onOpenReleasePage: (String) -> Unit,
) {
    val shown = release.notes.take(lines)
    if (shown.isNotEmpty()) {
        Text(
            text = heading,
            style = MaterialTheme.typography.labelLarge.copy(fontSize = 13.sp, fontWeight = FontWeight.SemiBold),
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(top = 4.dp, bottom = 8.dp),
        )
        Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
            shown.forEach { note ->
                Row(horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                    Box(
                        modifier = Modifier
                            .padding(top = 8.dp)
                            .size(4.dp)
                            .background(MaterialTheme.colorScheme.outline, CircleShape),
                    )
                    Text(
                        text = note,
                        style = MaterialTheme.typography.bodyMedium.copy(fontSize = 14.sp, lineHeight = 20.sp),
                        color = MaterialTheme.colorScheme.onSurface,
                        modifier = Modifier.weight(1f),
                    )
                }
            }
        }
    }
    val remaining = release.notes.size - shown.size
    val linkLabel = when {
        remaining > 0 -> "$remaining more on GitHub"
        shown.isEmpty() -> "Release notes on GitHub"
        else -> null
    }
    if (linkLabel != null && release.pageUrl.isNotBlank()) {
        Row(
            modifier = Modifier
                .padding(top = if (shown.isEmpty()) 0.dp else 10.dp)
                .clip(CircleShape)
                .clickable(role = Role.Button) { onOpenReleasePage(release.pageUrl) }
                .padding(vertical = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(6.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Text(
                text = linkLabel,
                style = MaterialTheme.typography.labelLarge.copy(fontSize = 14.sp, fontWeight = FontWeight.SemiBold),
                color = LocalLoopColors.current.action,
            )
            Icon(
                imageVector = AppIcons.OpenInNew,
                contentDescription = null,
                tint = LocalLoopColors.current.action,
                modifier = Modifier.size(16.dp),
            )
        }
    }
}

@Composable
private fun DownloadProgress(status: AppUpdateStatus.Downloading) {
    Column(modifier = Modifier.padding(top = 4.dp)) {
        if (status.totalBytes > 0) {
            LoopProgress(status.fraction, Modifier.fillMaxWidth())
        } else {
            AppProgressBar(fraction = null, modifier = Modifier.fillMaxWidth())
        }
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 8.dp),
            horizontalArrangement = Arrangement.SpaceBetween,
        ) {
            val metaStyle = MaterialTheme.typography.labelLarge.copy(fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
            Text(
                text = status.transferLabel(),
                style = metaStyle,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
            Text(
                text = if (status.totalBytes > 0) "${(status.fraction * 100).roundToInt()}%" else "Downloading",
                style = metaStyle,
                color = MaterialTheme.colorScheme.onSurfaceVariant,
            )
        }
    }
}

/** A small spinner for busy pill buttons. */
@Composable
internal fun ButtonSpinner() {
    AppButtonSpinner()
}

/** Runs a dialog or row button. */
internal fun AppUpdateActions.perform(action: AppUpdateAction, state: AppUpdateState) {
    when (action) {
        AppUpdateAction.Check -> onCheck()
        AppUpdateAction.OpenUpdate -> onOpenUpdate()
        AppUpdateAction.Download -> onDownload()
        AppUpdateAction.CancelDownload -> onCancelDownload()
        AppUpdateAction.Install -> onInstall()
        AppUpdateAction.Retry -> onRetry()
        AppUpdateAction.OpenReleasePage -> {
            val pageUrl = state.newerRelease?.pageUrl ?: state.currentRelease?.pageUrl
            onOpenReleasePage(pageUrl?.takeIf { it.isNotBlank() } ?: RELEASES_PAGE_URL)
            onCloseDialog()
        }
        AppUpdateAction.Later -> onLater()
        AppUpdateAction.Close -> onCloseDialog()
    }
}

internal const val RELEASES_PAGE_URL = "https://github.com/${GitHubReleaseSource.DEFAULT_REPOSITORY}/releases"
