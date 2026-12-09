package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import androidx.annotation.VisibleForTesting
import dagger.hilt.android.qualifiers.ApplicationContext

data class GrimmoryStoredSession(
    override val displayName: String,
    override val baseUrl: String,
    override val backupBaseUrl: String? = null,
    override val activeBaseUrl: String? = null,
    override val username: String,
    override val accessToken: String,
    override val refreshToken: String,
) : AccessTokenStoredSession, AddressedSession<GrimmoryStoredSession> {
    override val sourceType = com.example.unifiedreader.core.model.SourceType.GRIMMORY

    override fun withActiveBaseUrl(activeBaseUrl: String) = copy(activeBaseUrl = activeBaseUrl)
}

interface GrimmoryCredentialStore : SourceSessionStore<GrimmoryStoredSession>

internal class SharedPreferencesGrimmoryCredentialStore @VisibleForTesting internal constructor(
    preferences: SharedPreferences,
    cipher: GrimmoryCredentialCipher,
) : EncryptedCredentialStore<GrimmoryStoredSession>(preferences, cipher, sourceName = "Grimmory"),
    GrimmoryCredentialStore {
    constructor(
        @ApplicationContext context: Context,
        cipher: GrimmoryCredentialCipher = AndroidKeystoreGrimmoryCredentialCipher(),
    ) : this(context.credentialPreferences(GRIMMORY_CREDENTIALS_PREFERENCES_NAME), cipher)

    /** Grimmory always issues a refresh token: a sign-in saved without one is incomplete. */
    override fun sessionFrom(fields: StoredSessionFields, decrypt: (String) -> String?): GrimmoryStoredSession? =
        fields.refreshToken?.let { refreshToken ->
            GrimmoryStoredSession(
                displayName = fields.displayName,
                baseUrl = fields.baseUrl,
                backupBaseUrl = fields.backupBaseUrl,
                activeBaseUrl = fields.activeBaseUrl,
                username = fields.username,
                accessToken = fields.accessToken,
                refreshToken = refreshToken,
            )
        }
}

private const val GRIMMORY_CREDENTIALS_PREFERENCES_NAME = "unified_reader_grimmory_credentials"
