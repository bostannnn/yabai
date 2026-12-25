package com.example.unifiedreader.feature.settings

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.unit.dp
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.profile
import com.example.unifiedreader.ui.components.AppButton
import com.example.unifiedreader.ui.components.AppButtonSpinner
import com.example.unifiedreader.ui.components.AppIcons
import com.example.unifiedreader.ui.components.AppLayout
import com.example.unifiedreader.ui.components.AppTextButton
import com.example.unifiedreader.ui.components.AppTextField
import com.example.unifiedreader.ui.components.appTextButtonOnEdge
import com.example.unifiedreader.ui.components.LoopPrimaryAction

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
)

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

/** The "Server" group of a source page: address and credentials, then one Connect button. */
@Composable
internal fun ServerConnectionForm(
    state: ServerConnectionFormState,
    onDisplayNameChanged: (String) -> Unit,
    onBaseUrlChanged: (String) -> Unit,
    onBackupBaseUrlChanged: (String) -> Unit,
    onUsernameChanged: (String) -> Unit,
    onPasswordChanged: (String) -> Unit,
    onConnect: () -> Unit,
    modifier: Modifier = Modifier,
    // The first launch's connect page asks for the address and account only, under one wide Connect.
    showDisplayName: Boolean = true,
    fullWidthConnect: Boolean = false,
    onCancelConnect: () -> Unit = {},
) {
    val fieldsEnabled = !state.isConnecting

    BoxWithConstraints(modifier = modifier.fillMaxWidth()) {
        run {
            val layout = resolveSettingsAdaptiveLayout(maxWidth.value.toInt())
            Column(
                modifier = if (fullWidthConnect) Modifier else Modifier.padding(vertical = AppLayout.inset),
                verticalArrangement = Arrangement.spacedBy(12.dp),
            ) {
                if (showDisplayName) {
                    AppTextField(
                        value = state.displayName,
                        onValueChange = onDisplayNameChanged,
                        modifier = Modifier.fillMaxWidth(),
                        enabled = fieldsEnabled,
                        singleLine = true,
                        label = { Text("Name") },
                    )
                }
                ServerAddresses(
                    state, onBaseUrlChanged, onBackupBaseUrlChanged,
                    layout.useTwoColumnServerForm, fullWidthConnect,
                )
                ServerCredentials(state, onUsernameChanged, onPasswordChanged, layout.useTwoColumnServerForm)
                ServerActions(state, fullWidthConnect, onConnect, onCancelConnect)
            }
        }
    }
}

@Composable
private fun ServerAddresses(
    state: ServerConnectionFormState,
    onBaseUrlChanged: (String) -> Unit,
    onBackupBaseUrlChanged: (String) -> Unit,
    wide: Boolean,
    fullWidthConnect: Boolean,
) {
    var backup by rememberSaveable { mutableStateOf(false) }
    val fieldsEnabled = !state.isConnecting
    ServerFormFields(
        twoColumns = wide && !fullWidthConnect,
        first = {
            AppTextField(
                value = state.baseUrl,
                onValueChange = onBaseUrlChanged,
                modifier = Modifier.fillMaxWidth(),
                enabled = fieldsEnabled,
                singleLine = true,
                label = { Text("Server URL") },
                placeholder = { Text(state.sourceType.profile.serverUrlExample) },
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Uri),
            )
        },
        second = {
            if (fullWidthConnect && !backup && state.backupBaseUrl.isEmpty()) {
                AppTextButton(onClick = { backup = true }, modifier = Modifier.appTextButtonOnEdge(), enabled = fieldsEnabled) {
                    Text("Add backup URL")
                }
            } else AppTextField(
                value = state.backupBaseUrl,
                onValueChange = onBackupBaseUrlChanged,
                modifier = Modifier.fillMaxWidth(),
                enabled = fieldsEnabled,
                singleLine = true,
                label = { Text("Backup URL") },
                placeholder = { Text("https://books.example.com") },
                keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Uri),
            )
        },
    )
}

@Composable
private fun ServerCredentials(
    state: ServerConnectionFormState,
    onUsernameChanged: (String) -> Unit,
    onPasswordChanged: (String) -> Unit,
    wide: Boolean,
) {
    var isPasswordVisible by rememberSaveable { mutableStateOf(false) }
    val fieldsEnabled = !state.isConnecting
    ServerFormFields(
        twoColumns = wide,
        first = {
            AppTextField(
                value = state.username,
                onValueChange = onUsernameChanged,
                modifier = Modifier.fillMaxWidth(),
                enabled = fieldsEnabled,
                singleLine = true,
                label = { Text("Username") },
            )
        },
        second = {
            ServerPasswordField(
                password = state.password,
                hasStoredSession = state.hasStoredSession,
                isConnecting = state.isConnecting,
                isPasswordVisible = isPasswordVisible,
                onPasswordVisibilityChanged = { isPasswordVisible = it },
                onPasswordChanged = onPasswordChanged,
            )
        },
    )
}

/**
 * Under the form: what to do, what went wrong, or what it is doing ("Connecting to Grimmory."). A sign-in
 * shows no bar: the Connect button's spinner covers its one request, and a sync's bar is the Sync row's.
 */
@Composable
private fun ServerConnectionStatus(
    state: ServerConnectionFormState,
    modifier: Modifier = Modifier,
) {
    if (state.isError && state.message != null) {
        ServerProblemText(serverProblem(state.sourceType, state.message, state.hasStoredSession), modifier)
        return
    }
    Text(
        text = state.message ?: if (state.hasStoredSession) {
            "Signed in. Reconnect after changing the address or account."
        } else {
            "Sign in to sync this server's libraries."
        },
        style = MaterialTheme.typography.bodyMedium,
        color = MaterialTheme.colorScheme.onSurfaceVariant,
        modifier = modifier,
    )
}

@Composable
private fun ServerConnectButtonLabel(
    state: ServerConnectionFormState,
    actionState: ServerConnectionActionState,
) {
    if (actionState.activeAction == ServerConnectionAction.Connect) {
        SettingsButtonProgressIndicator()
    } else {
        Text(if (state.hasStoredSession) "Reconnect" else "Connect")
    }
}

@Composable
internal fun SettingsButtonProgressIndicator() {
    AppButtonSpinner()
}

internal val SettingsActionButtonMinHeight = 40.dp

@Composable
private fun ServerPasswordField(
    password: String,
    hasStoredSession: Boolean,
    isConnecting: Boolean,
    isPasswordVisible: Boolean,
    onPasswordVisibilityChanged: (Boolean) -> Unit,
    onPasswordChanged: (String) -> Unit,
) {
    AppTextField(
        value = password,
        onValueChange = onPasswordChanged,
        modifier = Modifier.fillMaxWidth(),
        enabled = !isConnecting,
        singleLine = true,
        label = { Text("Password") },
        placeholder = { if (hasStoredSession) Text("Saved") },
        visualTransformation = if (isPasswordVisible) {
            VisualTransformation.None
        } else {
            PasswordVisualTransformation()
        },
        keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password),
        trailingIcon = {
            AppTextButton(
                onClick = { onPasswordVisibilityChanged(!isPasswordVisible) },
                enabled = password.isNotEmpty() && !isConnecting,
            ) {
                Text(if (isPasswordVisible) "Hide" else "Show")
            }
        },
    )
}

@Composable
private fun ServerFormFields(
    twoColumns: Boolean,
    first: @Composable () -> Unit,
    second: @Composable () -> Unit,
) {
    if (twoColumns) {
        Row(
            modifier = Modifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
        ) {
            Box(modifier = Modifier.weight(1f)) { first() }
            Box(modifier = Modifier.weight(1f)) { second() }
        }
    } else {
        first()
        second()
    }
}

@Composable
private fun ServerActions(
    state: ServerConnectionFormState,
    fullWidthConnect: Boolean,
    onConnect: () -> Unit,
    onCancelConnect: () -> Unit,
) {
    val actionState = buildServerConnectionActionState(state)
    if (fullWidthConnect || actionState.activeAction == ServerConnectionAction.Connect) {
        if (state.message != null) ServerConnectionStatus(state = state)
        if (actionState.activeAction == ServerConnectionAction.Connect) {
            AppTextButton(onClick = onCancelConnect, modifier = Modifier.appTextButtonOnEdge()) { Text("Cancel") }
        } else {
            LoopPrimaryAction(
                when {
                    state.isError -> "Try again"
                    state.hasStoredSession -> "Reconnect"
                    else -> "Connect"
                },
                AppIcons.Cloud, onConnect, enabled = state.canConnect,
            )
        }
    } else {
        Row(
            modifier = Modifier
                .fillMaxWidth()
                .padding(top = 4.dp),
            horizontalArrangement = Arrangement.spacedBy(12.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            ServerConnectionStatus(
                state = state,
                modifier = Modifier.weight(1f),
            )
            AppButton(
                onClick = onConnect,
                enabled = state.canConnect,
                modifier = Modifier.heightIn(min = SettingsActionButtonMinHeight),
            ) {
                ServerConnectButtonLabel(state = state, actionState = actionState)
            }
        }
    }
}
