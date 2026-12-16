package com.example.unifiedreader

import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextOverflow
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanelHeader
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.components.LoopDetailSheet
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.theme.LocalLoopColors
import java.io.IOException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/** A displayed name is enough for feedback. Never retain a document URI or an activity for retry. */
class LocalBookImport {
    private val pending = mutableStateListOf<String>()
    private val failed = mutableStateListOf<String>()
    private var hidden by mutableStateOf(false)
    val running: Boolean get() = pending.isNotEmpty()

    internal val notice: ImportNotice?
        get() = when {
            running && !hidden -> ImportNotice(pending.first(), pending.size, failed = false)
            !running && failed.isNotEmpty() -> ImportNotice(failed.first(), failed.size, failed = true)
            else -> null
        }

    internal fun dismiss(shown: ImportNotice) {
        if (shown.failed) failed.clear() else hidden = true
    }

    suspend fun read(uri: Uri, toasts: AppToastState, load: suspend (Uri) -> ReadableItem?) {
        val name = uri.lastPathSegment?.substringAfterLast('/')?.substringAfterLast(':')
            ?.takeIf { '.' in it } ?: "Selected file"
        if (!running) hidden = false
        pending.add(name)
        val book = try {
            load(uri)
        } catch (_: SecurityException) {
            null
        } catch (_: IOException) {
            null
        } finally {
            pending.remove(name)
        }
        currentCoroutineContext().ensureActive()
        if (book != null) toasts.show(AppToasts.imported(book)) else failed.add(name)
    }
}

internal data class ImportNotice(val name: String, val count: Int, val failed: Boolean) {
    val title get() = when {
        !failed -> "Importing"
        count == 1 -> "Can’t read this file"
        else -> "Can’t read these files"
    }
}

@Composable
internal fun LocalImportNotice(state: LocalBookImport, choose: () -> Unit, modifier: Modifier = Modifier) {
    val notice = state.notice ?: return
    LoopDetailSheet(onDismissRequest = { state.dismiss(notice) }, modifier = modifier) {
        AppPanelHeader(notice.title, prominent = true, onClose = { dismiss() })
        Column(
            Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(AppLayout.inset)
                .semantics { liveRegion = LiveRegionMode.Polite },
            verticalArrangement = Arrangement.spacedBy(AppLayout.inset),
        ) {
            ImportFileDetails(notice)
            if (notice.failed) {
                Text("Choose an EPUB, PDF, CBZ or CBR file you can open on this device.")
                LoopPrimaryAction(
                    "Choose another", AppIcons.ArrowForward,
                    onClick = {
                        state.dismiss(notice)
                        choose()
                    },
                )
            } else {
                AppProgressBar(fraction = null, modifier = Modifier.fillMaxWidth())
            }
        }
    }
}

@Composable
private fun ImportFileDetails(notice: ImportNotice) {
    val colors = LocalLoopColors.current
    Row(horizontalArrangement = Arrangement.spacedBy(AppLayout.inset), verticalAlignment = Alignment.CenterVertically) {
        Icon(AppIcons.Description, contentDescription = null, tint = colors.action)
        Column {
            Text(
                if (notice.count == 1) notice.name else "${notice.count} files",
                style = MaterialTheme.typography.titleMedium, maxLines = 2, overflow = TextOverflow.Ellipsis,
            )
            Text(
                if (notice.failed) "Unreadable or unsupported" else "Reading metadata",
                style = MaterialTheme.typography.bodyMedium, color = colors.muted,
            )
        }
    }
}
