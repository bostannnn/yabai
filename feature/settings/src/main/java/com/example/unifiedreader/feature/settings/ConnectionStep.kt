package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.sp
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.LoopLayout
import com.example.unifiedreader.ui.components.LoopPrimaryAction

@Composable
internal fun ConnectionStep(
    entry: SourceSettingsEntry,
    cancel: () -> Unit,
    initiallyEditing: Boolean = false,
    connect: () -> Unit,
) {
    val connection = entry.connection
    var editing by rememberSaveable(entry.sourceType) { mutableStateOf(initiallyEditing) }
    val submit = {
        editing = false
        connect()
    }
    val waiting = connection.isConnecting && connection.activeAction == ServerConnectionAction.Connect
    if (waiting || connection.isError && !editing) {
        Column(
            modifier = Modifier.fillMaxWidth().padding(vertical = AppLayout.sectionGap),
            verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
        ) {
            SourceHeading(entry.sourceType, if (waiting) "Connecting" else "Can’t connect")
            if (waiting) {
                connection.message?.let { SourceStartLead(it) }
            } else {
                SourceStartLead("Check your server address and credentials, then try again.")
            }
            if (waiting) {
                AppProgressBar(fraction = null, modifier = Modifier.fillMaxWidth())
                AppTextButton(onClick = cancel, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                    Text("Cancel")
                }
            } else {
                LoopPrimaryAction("Try again", AppIcons.Refresh, submit, enabled = connection.canSubmit)
                AppTextButton(onClick = { editing = true }, modifier = Modifier.align(Alignment.CenterHorizontally)) {
                    Text("Edit details")
                }
            }
        }
    } else {
        ConnectionFields(entry, submit, cancel)
    }
}

@Composable
private fun ConnectionFields(entry: SourceSettingsEntry, submit: () -> Unit, cancel: () -> Unit) {
    val connection = entry.connection
    Column {
        SourceHeading(entry.sourceType)
        SourceStartLead(text = "Sign in with the account you use on your server.")
        Spacer(modifier = Modifier.height(AppLayout.sectionGap))
        ServerConnectionForm(
            state = connection.toFormState(),
            onDisplayNameChanged = entry.actions.onDisplayNameChanged,
            onBaseUrlChanged = entry.actions.onBaseUrlChanged,
            onBackupBaseUrlChanged = entry.actions.onBackupBaseUrlChanged,
            onUsernameChanged = entry.actions.onUsernameChanged,
            onPasswordChanged = entry.actions.onPasswordChanged,
            onConnect = submit,
            onCancelConnect = cancel,
            showDisplayName = false,
            fullWidthConnect = true,
        )
        Text(
            text = "If the first address doesn’t respond, Yabai tries the backup URL.",
            style = MaterialTheme.typography.bodySmall.copy(fontSize = 13.sp, lineHeight = 18.sp),
            color = MaterialTheme.colorScheme.onSurfaceVariant,
            modifier = Modifier.padding(
                start = LoopLayout.fieldHintInset,
                end = LoopLayout.fieldHintInset,
                top = LoopLayout.fieldHintTopGap,
            ),
        )
    }
}
