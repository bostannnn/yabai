package com.example.unifiedreader.feature.settings

import androidx.activity.compose.LocalActivity
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.runtime.setValue
import com.example.unifiedreader.core.model.SourceType

/**
 * Puts the saved server back over what was typed in Edit account and not sent, whichever way the reader leaves: a
 * half-typed address must not leave the library disconnected. Back to another settings page also ends a sign-in under
 * way; leaving Settings lets it finish. Turning the device keeps what was typed.
 */
@Composable
internal fun RestoreAccountOnLeave(page: SettingsPage?, sources: List<SourceSettingsEntry>) {
    var editing by remember { mutableStateOf<SourceType?>(null) }
    val entries by rememberUpdatedState(sources)
    LaunchedEffect(page) {
        val now = (page as? SettingsPage.SourceDetail)?.takeIf { it.topic == SourceTopic.Account }?.sourceType
        editing?.takeIf { it != now }?.let { left -> entries.find { it.sourceType == left }?.actions?.onCancelConnect?.invoke() }
        editing = now
    }
    val activity = LocalActivity.current
    DisposableEffect(activity) {
        onDispose {
            val left = entries.find { it.sourceType == editing }
            if (left != null && !left.connection.isConnecting && activity?.isChangingConfigurations != true) {
                left.actions.onCancelConnect()
            }
        }
    }
}
