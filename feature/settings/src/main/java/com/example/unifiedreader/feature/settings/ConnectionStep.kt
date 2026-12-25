package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction

/** Signing in on the first launch: the form, then the wait, then what went wrong with a way back to the form. */
@Composable
internal fun ConnectionStep(
    entry: SourceSettingsEntry,
    bar: SourceStartBar,
    cancel: () -> Unit,
    initiallyEditing: Boolean = false,
    // Leaves a form opened over a server that is already signed in.
    onCloseForm: (() -> Unit)? = null,
    connect: () -> Unit,
) {
    val connection = entry.connection
    var editing by rememberSaveable(entry.sourceType) { mutableStateOf(initiallyEditing) }
    val submit = {
        editing = false
        connect()
    }
    val wide = Modifier.fillMaxWidth()
    when {
        connection.isConnecting && connection.activeAction == ServerConnectionAction.Connect -> SourceStartPage(
            bar = bar,
            statement = {
                SourceHeading(entry.sourceType, "Connecting")
                connection.message?.let { SourceStartLead(it) }
            },
        ) {
            AppProgressBar(fraction = null, modifier = wide.padding(vertical = AppLayout.gridGap))
            LoopSecondaryAction("Cancel", cancel, wide)
        }
        connection.isError && !editing -> SourceStartPage(
            bar = bar,
            statement = {
                SourceHeading(entry.sourceType, "Can't connect")
                ServerProblemLead(serverProblem(entry.sourceType, connection.message ?: ConnectionFailedHint, signedIn = false))
            },
        ) {
            LoopPrimaryAction("Try again", AppIcons.Refresh, submit, wide, enabled = connection.canSubmit)
            LoopSecondaryAction("Edit details", { editing = true }, wide)
        }
        else -> SourceStartPage(
            bar = bar,
            startsAtTop = true,
            statement = {
                SourceHeading(entry.sourceType)
                SourceStartLead("Sign in with the account you use on your server.")
            },
        ) {
            ServerConnectionForm(
                state = connection.toFormState(),
                actions = entry.actions,
                onConnect = submit,
                onCancelConnect = cancel,
                showDisplayName = false,
            )
            if (onCloseForm != null) LoopSecondaryAction("Cancel", onCloseForm, wide)
        }
    }
}

private const val ConnectionFailedHint = "Check your server address and credentials, then try again."
