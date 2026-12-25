package com.example.unifiedreader.feature.updates

import kotlin.math.roundToLong

/** What a row or dialog button does. */
internal enum class AppUpdateAction {
    Check,
    OpenUpdate,
    Download,
    CancelDownload,
    Install,
    Retry,
    OpenReleasePage,
    Later,
    Close,
}

internal enum class AppUpdateTone { Normal, Accent, Error }

internal data class AppUpdateButton(
    val label: String,
    val action: AppUpdateAction,
    val filled: Boolean = false,
    val busy: Boolean = false,
)

/** The Version row in Settings › About for one updater state: the state as the title, what to know about it below. */
internal data class VersionRowCopy(
    val title: String,
    val supporting: String,
    val tone: AppUpdateTone = AppUpdateTone.Normal,
    val showsCheck: Boolean = false,
    val progress: Float? = null,
    val button: AppUpdateButton?,
)

internal fun versionRowCopy(
    versionName: String,
    state: AppUpdateState,
    lastCheckedLabel: String?,
): VersionRowCopy = when (val status = state.status) {
    AppUpdateStatus.Idle -> VersionRowCopy(
        title = "Check for updates",
        supporting = listOfNotNull(versionName, lastCheckedLabel?.let { "checked $it" }).joinToString(" · "),
        button = AppUpdateButton("Check for updates", AppUpdateAction.Check),
    )
    AppUpdateStatus.Checking -> VersionRowCopy(
        title = "Checking for updates",
        supporting = "Asking GitHub",
        button = AppUpdateButton("Checking", AppUpdateAction.Check, busy = true),
    )
    AppUpdateStatus.UpToDate -> VersionRowCopy(
        title = "Up to date",
        supporting = "$versionName is the latest version",
        showsCheck = true,
        button = AppUpdateButton("Check for updates", AppUpdateAction.Check),
    )
    is AppUpdateStatus.Available -> VersionRowCopy(
        title = "${status.release.version} is available",
        supporting = "${formatUpdateSize(status.release.apk.sizeBytes)} to download",
        tone = AppUpdateTone.Accent,
        button = AppUpdateButton("Update", AppUpdateAction.OpenUpdate, filled = true),
    )
    is AppUpdateStatus.Downloading -> VersionRowCopy(
        title = "Downloading ${status.release.version}",
        supporting = status.transferLabel(),
        progress = status.fraction.takeIf { status.totalBytes > 0 },
        button = AppUpdateButton("Cancel", AppUpdateAction.CancelDownload),
    )
    is AppUpdateStatus.Downloaded -> VersionRowCopy(
        title = "${status.release.version} is ready",
        supporting = "Downloaded and verified",
        tone = AppUpdateTone.Accent,
        button = AppUpdateButton("Install", AppUpdateAction.Install, filled = true),
    )
    is AppUpdateStatus.Installing -> VersionRowCopy(
        title = "Installing ${status.release.version}",
        supporting = "Android's installer is at work",
        tone = AppUpdateTone.Accent,
        button = AppUpdateButton("Installing", AppUpdateAction.Install, busy = true),
    )
    is AppUpdateStatus.Failed -> when (status.failure) {
        AppUpdateFailure.CheckFailed -> VersionRowCopy(
            title = "Couldn't check for updates",
            supporting = "Couldn't reach GitHub. Check the connection.",
            tone = AppUpdateTone.Error,
            button = AppUpdateButton("Try again", AppUpdateAction.Retry),
        )
        else -> {
            val copy = failureCopy(status.failure, versionName)
            VersionRowCopy(
                title = copy.title,
                supporting = copy.body,
                tone = AppUpdateTone.Error,
                button = copy.confirm,
            )
        }
    }
}

/** A dialog's words and buttons. [dismiss] is the tonal one, [confirm] the filled one. */
internal data class DialogCopy(
    val title: String,
    val body: String,
    val dismiss: AppUpdateButton,
    val confirm: AppUpdateButton?,
)

internal fun failureCopy(failure: AppUpdateFailure, installedVersion: String): DialogCopy {
    val close = AppUpdateButton("Close", AppUpdateAction.Close)
    val tryAgain = AppUpdateButton("Try again", AppUpdateAction.Retry, filled = true)
    val openOnGitHub = AppUpdateButton("Open on GitHub", AppUpdateAction.OpenReleasePage, filled = true)
    return when (failure) {
        AppUpdateFailure.CheckFailed -> DialogCopy(
            title = "Couldn't check for updates",
            body = "Couldn’t reach GitHub. Check your connection and try again.",
            dismiss = close,
            confirm = tryAgain,
        )
        is AppUpdateFailure.DownloadFailed -> DialogCopy(
            title = "Download stopped",
            body = if (failure.downloadedBytes > 0) {
                val progress = transferLabel(failure.downloadedBytes, failure.totalBytes)
                "The connection to GitHub dropped at $progress."
            } else {
                "The download from GitHub didn't start. Check the connection and try again."
            },
            dismiss = close,
            confirm = tryAgain.copy(label = "Retry"),
        )
        AppUpdateFailure.Damaged -> DialogCopy(
            title = "Download damaged",
            body = "The downloaded file failed verification. Yabai deleted it.",
            dismiss = close,
            confirm = tryAgain.copy(label = "Download again"),
        )
        AppUpdateFailure.DifferentKey -> DialogCopy(
            title = "Different signing key",
            body = "The update’s signature doesn’t match Yabai $installedVersion. Nothing was installed.",
            dismiss = close,
            confirm = openOnGitHub,
        )
        AppUpdateFailure.NotThisApp -> DialogCopy(
            title = "Package mismatch",
            body = "This file belongs to a different app. Yabai deleted it.",
            dismiss = close,
            confirm = openOnGitHub,
        )
        AppUpdateFailure.NotNewer -> DialogCopy(
            title = "Version mismatch",
            body = "This build is the same as or older than the installed app. Nothing was installed.",
            dismiss = close,
            confirm = openOnGitHub,
        )
        is AppUpdateFailure.NotEnoughSpace -> DialogCopy(
            title = "Not enough space",
            body = "${formatUpdateSize(failure.neededBytes)} required · ${formatUpdateSize(failure.freeBytes)} available",
            dismiss = close,
            confirm = tryAgain,
        )
        AppUpdateFailure.InstallCancelled -> DialogCopy(
            title = "Installation cancelled",
            body = "The verified download is still available.",
            dismiss = AppUpdateButton("Later", AppUpdateAction.Close),
            confirm = AppUpdateButton("Resume", AppUpdateAction.Retry, filled = true),
        )
        is AppUpdateFailure.InstallFailed -> DialogCopy(
            title = "Installation failed",
            body = buildString {
                append("Android's installer stopped")
                failure.message?.takeIf { it.isNotBlank() }?.let { append(" (").append(it.trim()).append(')') }
                append(". Try again, or install it from the release page on GitHub.")
            },
            dismiss = close,
            confirm = tryAgain,
        )
    }
}

/** Sizes the way Android's own settings show them: decimal megabytes, "61 MB" or "9.4 MB". */
internal fun formatUpdateSize(bytes: Long): String {
    val megabytes = bytes / 1_000_000.0
    return when {
        bytes < 0 -> "0 MB"
        megabytes >= 10 -> "${megabytes.roundToLong()} MB"
        megabytes >= 1 -> "${(megabytes * 10).roundToLong() / 10.0} MB"
        else -> "${(bytes / 1_000.0).roundToLong()} KB"
    }
}

/** The release notes the offer shows before "N more on GitHub". */
internal const val OFFER_NOTE_LINES = 4

internal fun AppUpdateStatus.Downloading.transferLabel(): String = transferLabel(downloadedBytes, totalBytes)

private fun transferLabel(downloadedBytes: Long, totalBytes: Long): String {
    val received = formatUpdateSize(downloadedBytes)
    return if (totalBytes > 0) "$received of " + formatUpdateSize(totalBytes) else received
}
