package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppProgressBar
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.components.LoopPrimaryAction
import com.example.unifiedreader.ui.components.LoopSecondaryAction
import com.example.unifiedreader.ui.components.LoopSettingsLayout
import com.example.unifiedreader.ui.components.appTextButtonOnEdge
import com.example.unifiedreader.ui.theme.LocalLoopColors

internal data class ServerConnectionFormState(
    val displayName: String,
    val baseUrl: String,
    val backupBaseUrl: String,
    val username: String,
    val password: String,
    val hasStoredSession: Boolean,
    val isConnecting: Boolean,
    val activeAction: ServerConnectionAction?,
    val syncProgressFraction: Float?,
    val syncProgressLabel: String?,
    val message: String?,
    val isError: Boolean,
    val canConnect: Boolean,
    val sourceType: SourceType,
) {
    override fun toString() = "ServerConnectionFormState(source=$sourceType)"
}

enum class ServerConnectionAction {
    Connect,
    Sync,
    FastSync,
    FullSync,
}

internal data class ServerConnectionActionState(
    val showSyncButton: Boolean,
    val activeAction: ServerConnectionAction?,
    val isBusy: Boolean,
) {
    val canSync: Boolean
        get() = showSyncButton && !isBusy
}

internal fun buildServerConnectionActionState(
    state: ServerConnectionFormState,
): ServerConnectionActionState {
    return ServerConnectionActionState(
        showSyncButton = state.hasStoredSession,
        activeAction = state.activeAction.takeIf { state.isConnecting },
        isBusy = state.isConnecting,
    )
}

/**
 * Address and account in one column, then the one button that signs in. While it does, the button gives way to
 * the wait and Cancel; when it fails, the reason stands over Try again.
 */
@Composable
internal fun ServerConnectionForm(
    state: ServerConnectionFormState,
    actions: RemoteSourceSettingsActions,
    onConnect: () -> Unit,
    onCancelConnect: () -> Unit,
    modifier: Modifier = Modifier,
    // The first launch asks for the address and the account only; the name is the server's until you change it.
    showDisplayName: Boolean = true,
) {
    val enabled = !state.isConnecting
    Column(
        modifier = modifier.widthIn(max = LoopSettingsLayout.formWidth).fillMaxWidth(),
        verticalArrangement = Arrangement.spacedBy(AppLayout.gridGap),
    ) {
        val signIn = state.sourceType.signIn
        if (showDisplayName && signIn == ServerSignIn.Account) {
            ServerField("Name", state.displayName, actions.onDisplayNameChanged, enabled)
        }
        ServerField(
            "Server URL", state.baseUrl, actions.onBaseUrlChanged, enabled,
            example = state.sourceType.profile.serverUrlExample, keyboard = KeyboardType.Uri,
        )
        var backup by rememberSaveable { mutableStateOf(false) }
        if (backup || state.backupBaseUrl.isNotEmpty()) {
            Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
                ServerField(
                    "Backup URL", state.backupBaseUrl, actions.onBackupBaseUrlChanged, enabled,
                    example = "https://books.example.com", keyboard = KeyboardType.Uri,
                )
                Text(
                    "Yabai tries this address when the first one doesn't answer.",
                    style = MaterialTheme.typography.bodySmall, color = LocalLoopColors.current.muted,
                )
            }
        } else {
            AppTextButton(onClick = { backup = true }, modifier = Modifier.appTextButtonOnEdge(), enabled = enabled) {
                Icon(AppIcons.Add, contentDescription = null, modifier = Modifier.padding(end = AppLayout.headingGap))
                Text("Add backup URL")
            }
        }
        if (signIn == ServerSignIn.Account) {
            ServerField("Username", state.username, actions.onUsernameChanged, enabled)
        }
        Column(verticalArrangement = Arrangement.spacedBy(AppLayout.headingGap)) {
            ServerPasswordField(signIn, state.password, state.hasStoredSession, enabled, actions.onPasswordChanged)
            signIn.help?.let {
                Text(it, style = MaterialTheme.typography.bodySmall, color = LocalLoopColors.current.muted)
            }
        }
        ServerFormAction(state, onConnect, onCancelConnect)
    }
}

@Composable
private fun ServerField(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    enabled: Boolean,
    example: String? = null,
    keyboard: KeyboardType = KeyboardType.Text,
) {
    AppTextField(
        value = value,
        onValueChange = onValueChange,
        modifier = Modifier.fillMaxWidth(),
        enabled = enabled,
        singleLine = true,
        label = { Text(label) },
        placeholder = { if (example != null) Text(example) },
        keyboardOptions = KeyboardOptions(keyboardType = keyboard),
    )
}

@Composable
private fun ServerPasswordField(
    signIn: ServerSignIn,
    password: String,
    hasStoredSession: Boolean,
    enabled: Boolean,
    onPasswordChanged: (String) -> Unit,
) {
    var visible by if (signIn == ServerSignIn.Key) {
        rememberSaveable(enabled) { mutableStateOf(false) }
    } else {
        rememberSaveable { mutableStateOf(false) }
    }
    AppTextField(
        value = password,
        onValueChange = { onPasswordChanged(signIn.input(it)) },
        modifier = Modifier.fillMaxWidth(),
        enabled = enabled,
        singleLine = true,
        label = { Text(signIn.secretLabel) },
        placeholder = { if (hasStoredSession) Text("Saved") },
        visualTransformation = if (visible) VisualTransformation.None else PasswordVisualTransformation(),
        keyboardOptions = if (signIn == ServerSignIn.Key) {
            KeyboardOptions(keyboardType = KeyboardType.Password, autoCorrectEnabled = false)
        } else {
            KeyboardOptions(keyboardType = KeyboardType.Password)
        },
        trailingIcon = {
            AppTextButton(onClick = { visible = !visible }, enabled = password.isNotEmpty() && enabled) {
                Text(if (visible) "Hide" else "Show")
            }
        },
    )
}

@Composable
private fun ServerFormAction(
    state: ServerConnectionFormState,
    onConnect: () -> Unit,
    onCancelConnect: () -> Unit,
) {
    val wide = Modifier.fillMaxWidth()
    val message = state.message
    when {
        message == null -> Unit
        state.isError -> ServerProblemText(serverProblem(state.sourceType, message, signedIn = false))
        else -> SettingsPageLine(message)
    }
    if (buildServerConnectionActionState(state).activeAction == ServerConnectionAction.Connect) {
        AppProgressBar(fraction = null, modifier = wide)
        LoopSecondaryAction("Cancel", onCancelConnect, wide)
    } else {
        val label = when {
            state.isError -> "Try again"
            state.hasStoredSession -> "Reconnect"
            else -> "Connect"
        }
        LoopPrimaryAction(label, AppIcons.Cloud, onConnect, wide.padding(top = AppLayout.headingGap), enabled = state.canConnect)
    }
}

@Composable
internal fun SettingsButtonProgressIndicator() {
    AppButtonSpinner()
}

internal val SettingsActionButtonMinHeight = 40.dp
