package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import com.example.unifiedreader.core.model.LibrarySyncState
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
    val instanceId: String? = null,
    override val librarySync: LibrarySyncState = LibrarySyncState(),
) : AccessTokenStoredSession, AddressedSession<BookOrbitStoredSession>, VersionedSourceSession,
    SourceSyncRequest, LibrarySyncSession {
    override val libraryCacheKey get() = instanceId.orEmpty()
    override val sourceType = SourceType.BOOKORBIT
    override val username = ""
    override val refreshToken: String? = null
    override fun sameAccount(other: StoredSourceSession) =
        other is BookOrbitStoredSession && accessToken == other.accessToken && sameInstance(other)

    internal fun sameInstance(other: BookOrbitStoredSession): Boolean {
        if (!instanceId.isNullOrBlank() && !other.instanceId.isNullOrBlank()) return instanceId == other.instanceId
        val primary = normalizeServerBaseUrl(baseUrl) ?: return false
        return primary == normalizeServerBaseUrl(other.baseUrl)
    }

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
        instanceId = decrypt(INSTANCE),
        librarySync = LibrarySyncState(
            ids = decrypt(LIBRARIES).orEmpty().split(',').filter(String::isNotBlank).toSet(),
            confirmed = decrypt(CONFIRMED).toBoolean(),
            lastSyncedAt = decrypt(LAST_SYNC)?.toLongOrNull(),
        ),
    )

    override fun extraFields(session: BookOrbitStoredSession) = mapOf(
        DOWNLOAD to session.canDownload.toString(),
        VERSION to session.serverVersion,
        INSTANCE to session.instanceId,
        // BookOrbit library IDs are namespaced integers.
        LIBRARIES to session.librarySync.ids.joinToString(",").ifEmpty { null },
        CONFIRMED to session.librarySync.confirmed.toString(),
        LAST_SYNC to session.librarySync.lastSyncedAt?.toString(),
    )

    private companion object {
        const val DOWNLOAD = "can_download"
        const val VERSION = "server_version"
        const val INSTANCE = "instance_id"
        const val LIBRARIES = "sync_libraries"
        const val CONFIRMED = "libraries_confirmed"
        const val LAST_SYNC = "last_sync"
    }
}
