package com.example.unifiedreader.feature.library

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.LibraryView
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonDefaults
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.LoopEmptyMessage
import com.example.unifiedreader.ui.components.LoopIcons
import com.example.unifiedreader.ui.theme.LocalLoopColors

/** Why the grid is empty, which decides what the empty state says and offers. */
internal enum class LibraryEmptyReason {
    /** The search (and maybe filters) matched nothing. */
    NoSearchMatches,

    /** The filters matched nothing. */
    NoFilterMatches,

    /** A server source has nothing to show because it cannot be reached. */
    SourceUnreachable,

    /** A server source was never connected (no stored session), so it has nothing to sync. */
    SourceNotConnected,

    /** The source has no books at all. */
    Empty,
}

internal fun libraryEmptyReason(
    searchActive: Boolean,
    filtersActive: Boolean,
    sourceUnreachable: Boolean,
    sourceNotConnected: Boolean = false,
): LibraryEmptyReason = when {
    searchActive -> LibraryEmptyReason.NoSearchMatches
    filtersActive -> LibraryEmptyReason.NoFilterMatches
    sourceNotConnected -> LibraryEmptyReason.SourceNotConnected
    sourceUnreachable -> LibraryEmptyReason.SourceUnreachable
    else -> LibraryEmptyReason.Empty
}

/** Recovery actions appear only when their owner can perform them. */
@Composable
internal fun LibraryEmptyState(
    reason: LibraryEmptyReason,
    selectedSource: SourceType,
    onClearFilters: () -> Unit,
    modifier: Modifier = Modifier,
    // The heading's view when nothing else is picked: then it says what an empty one means.
    view: LibraryView? = null,
    onClearSearch: (() -> Unit)? = null,
    onImportFile: (() -> Unit)? = null,
    onConnectServer: (() -> Unit)? = null,
    onRetry: (() -> Unit)? = null,
    onSyncLibrary: (() -> Unit)? = null,
) {
    val source = selectedSource.displayName()
    val local = selectedSource == SourceType.LOCAL
    val (title, body) = view.takeIf { reason == LibraryEmptyReason.NoFilterMatches }?.let(::emptyViewCopy) ?: reason.copyFor(source, local)
    BoxWithConstraints(modifier.fillMaxWidth(), contentAlignment = Alignment.TopCenter) {
        // Loop's empty state starts 14% of the catalogue width below the heading.
        // Bound its offset on extra-wide windows and leave room for enlarged text to wrap.
        val inset = (maxWidth * 0.14f).coerceAtMost(160.dp)
        LoopEmptyMessage(title, body, Modifier.padding(top = inset + AppLayout.sectionGap, bottom = AppLayout.sectionGap)) {
            when (reason) {
                LibraryEmptyReason.NoFilterMatches -> RecoveryAction("Show all titles", onClearFilters)
                LibraryEmptyReason.SourceUnreachable -> onRetry?.let { RecoveryAction("Try again", it) }
                LibraryEmptyReason.SourceNotConnected -> onConnectServer?.let { RecoveryAction("Connect", it) }
                LibraryEmptyReason.Empty -> if (local) {
                    onImportFile?.let { RecoveryAction("Import a file", it) }
                    onConnectServer?.let { RecoveryAction("Connect a server", it, secondary = onImportFile != null) }
                } else {
                    onSyncLibrary?.let { RecoveryAction("Sync now", it) }
                }
                LibraryEmptyReason.NoSearchMatches -> onClearSearch?.let { RecoveryAction("Clear search", it) }
            }
        }
    }
}

private fun LibraryEmptyReason.copyFor(source: String, local: Boolean): Pair<String, String> = when (this) {
    LibraryEmptyReason.NoSearchMatches -> "No books match this search" to "Try fewer words, or search for an author or a series."
    LibraryEmptyReason.NoFilterMatches -> "No books match" to "Try a broader search or remove a filter."
    LibraryEmptyReason.SourceUnreachable -> "Can't reach $source" to "Check the address or your connection."
    LibraryEmptyReason.SourceNotConnected -> "$source isn't connected" to "Sign in to browse this library."
    LibraryEmptyReason.Empty -> if (local) {
        "Nothing here yet" to "Open an EPUB, PDF, CBZ or CBR file from this device."
    } else {
        "No books yet" to "Books added to $source will appear after the next sync."
    }
}

@Composable
private fun RecoveryAction(label: String, onClick: () -> Unit, secondary: Boolean = false) {
    val colors = LocalLoopColors.current
    AppButton(
        modifier = Modifier.padding(top = if (secondary) AppLayout.gridGap else AppLayout.headingGap)
            .fillMaxWidth().heightIn(min = 52.dp),
        onClick = onClick,
        colors = AppButtonDefaults.filledColors(
            containerColor = if (secondary) colors.soft else colors.action,
            contentColor = if (secondary) colors.action else colors.onAction,
        ),
    ) {
        Text(label, fontWeight = FontWeight.ExtraBold)
        if (!secondary) Icon(LoopIcons.ActionNext, null, Modifier.padding(start = AppLayout.headingGap).size(20.dp))
    }
}
