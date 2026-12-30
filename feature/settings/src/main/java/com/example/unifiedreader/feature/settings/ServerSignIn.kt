package com.example.unifiedreader.feature.settings

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.displayName
import com.example.unifiedreader.core.model.requiresUsername

/** The key uses the same transient, masked input as a password. */
internal enum class ServerSignIn(val secretLabel: String, val lead: String, val help: String? = null) {
    Account("Password", "Sign in with the account you use on your server."),
    Key(
        "API key",
        "Sign in with your BookOrbit API key.",
        "In BookOrbit, go to Settings › You › API keys. Choose Read and write. " +
            "For a regular key, select your libraries and tick Download books.",
    );

    val failureHint: String get() = when (this) {
        Account -> "Check your server address and credentials, then try again."
        Key -> "Check the server address and sign-in details, then try again."
    }

    fun input(value: String): String = when (this) {
        Account -> value
        Key -> value.trim()
    }
}

internal val SourceType.signIn: ServerSignIn
    get() = if (requiresUsername) ServerSignIn.Account else ServerSignIn.Key

internal fun SourceType.signInLine(): String = when (signIn) {
    ServerSignIn.Account -> "Sign in to read your ${displayName()} library here and keep your place on every device."
    ServerSignIn.Key -> "Sign in to read your ${displayName()} library here."
}

internal val RemoteSourceConnectionUiState.versionLine: String?
    get() = if (hasStoredSession && newerThanTested) {
        "This ${source.displayName()} is newer than yabai knows. If something stops working, update yabai."
    } else null
