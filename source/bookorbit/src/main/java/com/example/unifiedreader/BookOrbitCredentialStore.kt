package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.bookorbit.BookOrbitContract
import com.example.unifiedreader.data.bookorbit.BookOrbitVersion

/** The access-token slot holds the API key. There is no account name or refresh token. */
data class BookOrbitStoredSession(
    override val displayName: String,
    override val baseUrl: String,
    override val backupBaseUrl: String? = null,
    override val activeBaseUrl: String? = null,
    override val accessToken: String,
    val canDownload: Boolean = false,
    val serverVersion: String? = null,
) : AccessTokenStoredSession, AddressedSession<BookOrbitStoredSession>, VersionedSourceSession, SourceSyncRequest {
    override val sourceType = SourceType.BOOKORBIT
    override val username = ""
    override val refreshToken: String? = null
    override fun sameAccount(other: StoredSourceSession) = other is BookOrbitStoredSession && accessToken == other.accessToken
    override fun withActiveBaseUrl(activeBaseUrl: String) = copy(activeBaseUrl = activeBaseUrl)
    override fun toString() = "BookOrbitStoredSession"

    override val downloadWarning: String? get() = DOWNLOAD_PERMISSION.takeUnless { canDownload }

    override val newerThanTested: Boolean
        get() = BookOrbitVersion.parse(serverVersion)?.let { it > tested } == true

    private companion object {
        val tested = checkNotNull(BookOrbitVersion.parse(BookOrbitContract.TESTED_VERSION))
    }
}

interface BookOrbitCredentialStore : SourceSessionStore<BookOrbitStoredSession>

internal class SharedPreferencesBookOrbitCredentialStore(
    preferences: SharedPreferences,
    cipher: GrimmoryCredentialCipher,
) : EncryptedCredentialStore<BookOrbitStoredSession>(preferences, cipher, "BookOrbit"), BookOrbitCredentialStore {
    constructor(context: Context) : this(
        context.credentialPreferences("unified_reader_bookorbit_credentials"),
        AndroidKeystoreGrimmoryCredentialCipher(),
    )

    override fun sessionFrom(fields: StoredSessionFields, decrypt: (String) -> String?) = BookOrbitStoredSession(
        displayName = fields.displayName,
        baseUrl = fields.baseUrl,
        backupBaseUrl = fields.backupBaseUrl,
        activeBaseUrl = fields.activeBaseUrl,
        accessToken = fields.accessToken,
        canDownload = decrypt(DOWNLOAD).toBoolean(),
        serverVersion = decrypt(VERSION),
    )

    override fun extraFields(session: BookOrbitStoredSession) = mapOf(
        DOWNLOAD to session.canDownload.toString(),
        VERSION to session.serverVersion,
    )

    private companion object {
        const val DOWNLOAD = "can_download"
        const val VERSION = "server_version"
    }
}
