package com.example.unifiedreader

import android.net.Uri
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.ReadableItem
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppPanel
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppToastState
import com.example.unifiedreader.ui.theme.LoopType
import java.io.IOException
import kotlinx.coroutines.currentCoroutineContext
import kotlinx.coroutines.ensureActive

/** Only a picker result enters this state. No document URI or activity is retained for retry. */
class LocalBookImport {
    private var count by androidx.compose.runtime.mutableIntStateOf(0)
    val running: Boolean get() = count > 0
    var chooseAgain by mutableStateOf(false)
        private set

    fun consumeRetry() {
        chooseAgain = false
    }

    suspend fun read(uri: Uri, toasts: AppToastState, load: suspend (Uri) -> ReadableItem?) {
        count++
        val book = try {
            load(uri)
        } catch (_: SecurityException) {
            null
        } catch (_: IOException) {
            null
        } finally {
            count--
        }
        currentCoroutineContext().ensureActive()
        toasts.show(book?.let(AppToasts::imported) ?: AppToasts.unreadableFile { chooseAgain = true })
    }
}

@Composable
internal fun LocalImportNotice(state: LocalBookImport, choose: () -> Unit, modifier: Modifier = Modifier) {
    val openPicker by rememberUpdatedState(choose)
    if (state.chooseAgain) {
        LaunchedEffect(state) {
            state.consumeRetry()
            openPicker()
        }
    }
    if (state.running) {
        AppPanel(modifier = modifier.widthIn(max = 320.dp).semantics { liveRegion = LiveRegionMode.Polite }) {
            Column(Modifier.padding(AppLayout.inset), verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                Text("Importing book…", style = LoopType.synopsis)
                AppProgressBar(fraction = null)
            }
        }
    }
}
