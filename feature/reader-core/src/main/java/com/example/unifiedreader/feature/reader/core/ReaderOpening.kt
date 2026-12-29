package com.example.unifiedreader.feature.reader.core

import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.runtime.staticCompositionLocalOf
import com.example.unifiedreader.core.model.FormatType
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.theme.ReaderPageColors
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Job
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch

/** Where a reader is on its way to the first page. */
enum class ReaderOpeningStep {
    /** A server book's file is coming down. */
    Fetching,

    /** The file is being read. */
    Opening,

    /** The reader is looking for your place. */
    FindingPage,
}

/** Why a book couldn't open, as the error screen says it. */
sealed interface ReaderOpenFailure {
    data class ServerUnreachable(val source: SourceType) : ReaderOpenFailure

    data class ServerNotConnected(val source: SourceType) : ReaderOpenFailure

    /** An imported file that was moved or deleted. */
    data object LocalFileGone : ReaderOpenFailure

    /** A server book's download whose file is gone. */
    data object DownloadGone : ReaderOpenFailure

    data class DownloadDenied(val explanation: String) : ReaderOpenFailure

    data object DownloadFailed : ReaderOpenFailure

    data object NotReadable : ReaderOpenFailure

    data object NoComicPages : ReaderOpenFailure

    data object NoPdfPages : ReaderOpenFailure

    data object PdfUnreadable : ReaderOpenFailure

    data class Unsupported(val format: FormatType) : ReaderOpenFailure

    data object Unknown : ReaderOpenFailure
}

/** How a reader is doing: still opening, open, or failed. */
sealed interface ReaderOpenStatus {
    data class Opening(val step: ReaderOpeningStep) : ReaderOpenStatus

    data object Open : ReaderOpenStatus

    data class Failed(val failure: ReaderOpenFailure) : ReaderOpenStatus
}

/**
 * What the reader host shows over a book until its first page is there, or instead of it when it
 * can't open. Readers report to it with [ReportReaderOpening].
 */
@Stable
class ReaderOpeningState(initialStatus: ReaderOpenStatus = ReaderOpenStatus.Opening(ReaderOpeningStep.Opening)) {
    var status by mutableStateOf(initialStatus)
        internal set

    /** The colours the book opens on; the app's own until the reader says. */
    var colors by mutableStateOf<ReaderPageColors?>(null)
        internal set

    var pages by mutableIntStateOf(1)
        internal set

    /** The page on the screen is the first one, which in a comic or a PDF is usually its cover. */
    var isFirstPage by mutableStateOf(false)
        internal set

    /** What Try again does, when the reader can try again. */
    internal var retry: (() -> Unit)? = null
}

val LocalReaderOpening = staticCompositionLocalOf<ReaderOpeningState?> { null }

/**
 * A reader's report to its host: where it is ([status]), the [colors] it opens on, and what
 * [retry] does after a failure. Outside a reader host (previews, tests) it does nothing.
 */
@Composable
fun ReportReaderOpening(
    status: ReaderOpenStatus,
    colors: ReaderPageColors? = null,
    pages: Int = 1,
    isFirstPage: Boolean = false,
    retry: (() -> Unit)? = null,
) {
    val state = LocalReaderOpening.current ?: return
    SideEffect {
        state.status = status
        if (colors != null) state.colors = colors
        state.pages = pages.coerceIn(1, 2)
        state.isFirstPage = isFirstPage
        state.retry = retry
    }
}

/** The line under the author once an open takes longer than a moment. */
fun readerOpeningWords(
    step: ReaderOpeningStep,
    source: SourceType,
): String = when (step) {
    ReaderOpeningStep.Fetching -> "Getting it from ${source.displayName()}…"
    ReaderOpeningStep.Opening -> "Opening…"
    ReaderOpeningStep.FindingPage -> "Finding your page…"
}

/** The error screen's heading. */
fun ReaderOpenFailure.title(downloaded: Boolean = false): String = when (this) {
    is ReaderOpenFailure.Unsupported -> "Unsupported format"
    is ReaderOpenFailure.ServerUnreachable -> "Server unavailable"
    is ReaderOpenFailure.ServerNotConnected -> "Sign in again"
    ReaderOpenFailure.LocalFileGone -> "File moved or deleted"
    ReaderOpenFailure.DownloadGone -> "Download missing"
    is ReaderOpenFailure.DownloadDenied -> "Download permission needed"
    ReaderOpenFailure.DownloadFailed -> "Download interrupted"
    ReaderOpenFailure.NotReadable -> if (downloaded) "Download damaged" else "Unreadable file"
    ReaderOpenFailure.NoComicPages, ReaderOpenFailure.NoPdfPages -> "No readable pages"
    ReaderOpenFailure.PdfUnreadable -> "Can’t open this PDF"
    ReaderOpenFailure.Unknown -> "Couldn’t open this book"
}

/** The local picker imports a file. Remote failures must keep their server-specific recovery. */
internal fun ReaderOpenFailure.canChooseFile(source: SourceType): Boolean =
    source == SourceType.LOCAL && when (this) {
        ReaderOpenFailure.LocalFileGone, ReaderOpenFailure.NotReadable, ReaderOpenFailure.NoComicPages,
        ReaderOpenFailure.NoPdfPages, ReaderOpenFailure.PdfUnreadable, is ReaderOpenFailure.Unsupported -> true
        else -> false
    }

/** The error screen's reason, in a sentence that says what to do. */
fun ReaderOpenFailure.reason(downloaded: Boolean = false): String = when (this) {
    is ReaderOpenFailure.ServerUnreachable ->
        "${source.displayName()} didn’t answer. Check that you’re on the same network as your server, then try again."
    is ReaderOpenFailure.ServerNotConnected -> "You’re signed out of ${source.displayName()}. Reconnect to open this book."
    ReaderOpenFailure.LocalFileGone -> "Import it again from where it is now."
    ReaderOpenFailure.DownloadGone -> "Download it again to open this book."
    is ReaderOpenFailure.DownloadDenied -> explanation
    ReaderOpenFailure.DownloadFailed -> "The new download didn’t finish. Try downloading it again."
    ReaderOpenFailure.NotReadable -> if (downloaded) {
        "This copy can’t be read. Download it again to open this book."
    } else {
        "This file isn’t a book yabai can read. It may be damaged."
    }
    ReaderOpenFailure.NoComicPages -> "This archive has no pages yabai can show."
    ReaderOpenFailure.NoPdfPages -> "This PDF has no pages."
    ReaderOpenFailure.PdfUnreadable -> "This PDF is damaged or locked with a password."
    is ReaderOpenFailure.Unsupported -> "No reader is available for this format. Try a different format."
    ReaderOpenFailure.Unknown -> "Something went wrong while opening it."
}

/** The error screen's actions besides Back to library, the first filled. */
enum class ReaderErrorAction(val label: String) {
    TryAgain("Try again"),
    Reconnect("Reconnect"),
    DownloadAgain("Download again"),
}

/**
 * A broken download is fetched again rather than retried, and a signed-out server is signed in to.
 * A file that is gone, or a format no reader takes, can only be left.
 */
fun readerErrorActions(
    failure: ReaderOpenFailure,
    canRetry: Boolean,
    canDownloadAgain: Boolean,
    canReconnect: Boolean = false,
): List<ReaderErrorAction> {
    val retryHelps = when (failure) {
        is ReaderOpenFailure.ServerUnreachable,
        is ReaderOpenFailure.ServerNotConnected,
        ReaderOpenFailure.Unknown,
        -> true
        else -> false
    }
    val action = when {
        canDownloadAgain && failure in FixedByDownload -> ReaderErrorAction.DownloadAgain
        canReconnect && failure is ReaderOpenFailure.ServerNotConnected -> ReaderErrorAction.Reconnect
        canRetry && retryHelps -> ReaderErrorAction.TryAgain
        else -> null
    }
    return listOfNotNull(action)
}

/** Failures a new copy of the file can end. */
private val FixedByDownload = setOf(
    ReaderOpenFailure.DownloadFailed,
    ReaderOpenFailure.DownloadGone,
    ReaderOpenFailure.NotReadable,
    ReaderOpenFailure.NoComicPages,
    ReaderOpenFailure.NoPdfPages,
    ReaderOpenFailure.PdfUnreadable,
)

/** The one way forward on the recovery screen, named for what it does. */
internal class ReaderRecoveryAction(val label: String, val enabled: Boolean = true, val onClick: () -> Unit)

/**
 * "Download again" for a server book whose download is broken: whether [item] has a download
 * ([isDownloaded], read in composition so the host follows it), and [start], which removes the
 * broken one and returns true only after the replacement is ready to open.
 */
class ReaderDownloadAgain(
    val isDownloaded: (ReadableItem) -> Boolean,
    val start: suspend (ReadableItem) -> Boolean,
) {
    // Removal may have succeeded before the transfer failed.
    internal fun canStart(item: ReadableItem, failure: ReaderOpenFailure): Boolean =
        failure == ReaderOpenFailure.DownloadFailed || isDownloaded(item)
}

/** One reader's wait. Leaving cancels only the observer, never the download. */
internal class ReaderReplacement {
    var status by mutableStateOf<ReaderOpenStatus?>(null)
        private set
    private var observer: Job? = null

    fun start(scope: CoroutineScope, download: suspend () -> Boolean, reopen: () -> Unit) {
        if (status is ReaderOpenStatus.Opening) return
        status = ReaderOpenStatus.Opening(ReaderOpeningStep.Fetching)
        observer = scope.launch {
            var ready = false
            try {
                ready = download()
            } finally {
                if (isActive) {
                    status = if (ready) null else ReaderOpenStatus.Failed(ReaderOpenFailure.DownloadFailed)
                }
            }
            if (isActive && ready) reopen()
        }
    }

    fun leave() {
        observer?.cancel()
    }
}
