package com.example.unifiedreader

import android.content.Context
import android.content.SharedPreferences
import com.example.unifiedreader.core.model.LibrarySyncState
import com.example.unifiedreader.core.model.sha256Hex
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
    val readOnlyKey: Boolean = false,
    val heldVersion: String? = null,
    val mergedBooks: Map<Long, Long> = emptyMap(),
    val features: List<String> = emptyList(),
    val userId: Long? = null,
    val cardRevisions: Map<Long, String> = emptyMap(),
    val progressEchoes: Map<Long, Long> = emptyMap(),
    val goneItems: Set<String> = emptySet(),
    val finishThresholds: Map<String, Double> = emptyMap(),
    // Transient. Only the choice applied to Room is written to preferences.
    internal val requestedLibraries: Set<String>? = null,
    val changeMarks: OrbitChangeMarks? = null,
    internal val verifiedAddressHash: String? = null,
) : AccessTokenStoredSession, AddressedSession<BookOrbitStoredSession>, VersionedSourceSession,
    SourceSyncRequest, LibrarySyncSession {
    internal val pageCacheIdentity = (instanceId?.trim()?.takeIf(String::isNotEmpty)?.let { "instance:$it" }
        ?: "primary:" + (normalizeServerBaseUrl(baseUrl) ?: baseUrl.trim().trimEnd('/'))).sha256Hex()

    override val lastFullSyncAt get() = changeMarks?.fullSyncAt
    override val libraryCacheKey get() = listOfNotNull(instanceId, userId).joinToString(":")
    override val sourceType = SourceType.BOOKORBIT
    override val username = ""
    override val refreshToken: String? = null
    override fun sameAccount(other: StoredSourceSession) =
        other is BookOrbitStoredSession && accessToken == other.accessToken && sameInstance(other) &&
            (userId == null || other.userId == null || userId == other.userId)

    internal fun sameOwner(other: BookOrbitStoredSession) = sameInstance(other) &&
        if (userId != null) userId == other.userId else accessToken == other.accessToken

    internal fun sameInstance(other: BookOrbitStoredSession): Boolean {
        if (!instanceId.isNullOrBlank() && !other.instanceId.isNullOrBlank()) return instanceId == other.instanceId
        val primary = normalizeServerBaseUrl(baseUrl)
        return primary != null && primary == normalizeServerBaseUrl(other.baseUrl)
    }

    override fun withActiveBaseUrl(activeBaseUrl: String) = copy(activeBaseUrl = activeBaseUrl)
    override fun toString() = "BookOrbitStoredSession"

    override val uploadWarning: String? get() = when {
        queueHeld && readOnlyKey -> "$READING_PAUSED $READ_ONLY_KEY"
        queueHeld -> READING_PAUSED
        readOnlyKey -> READ_ONLY_KEY
        else -> null
    }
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
    override val index: OrbitIndexStore = OrbitIndexStore(),
) : BookOrbitCredentialStore by encryptedCredentials(preferences, cipher, index), OrbitIndexOwner {
    constructor(context: Context) : this(context, AndroidKeystoreGrimmoryCredentialCipher())

    private constructor(context: Context, cipher: GrimmoryCredentialCipher) : this(
        context.credentialPreferences("unified_reader_bookorbit_credentials"), cipher,
        OrbitIndexStore(context.credentialPreferences("unified_reader_bookorbit_index"), cipher),
    )
}

private fun encryptedCredentials(
    preferences: SharedPreferences, cipher: GrimmoryCredentialCipher, index: OrbitIndexStore,
): BookOrbitCredentialStore = object : EncryptedCredentialStore<BookOrbitStoredSession>(preferences, cipher, "BookOrbit"),
    BookOrbitCredentialStore {
    override fun sessionFrom(fields: StoredSessionFields, decrypt: (String) -> String?) = BookOrbitStoredSession(
        displayName = fields.displayName,
        baseUrl = fields.baseUrl,
        backupBaseUrl = fields.backupBaseUrl,
        activeBaseUrl = fields.activeBaseUrl,
        accessToken = fields.accessToken,
        readOnlyKey = decrypt(READ_ONLY).toBoolean(),
        features = decrypt(FEATURES).orEmpty().split(',').filter(String::isNotEmpty),
        heldVersion = decrypt(HELD),
        goneItems = decrypt(GONE).orEmpty().split(',').mapNotNull { it.toLongOrNull()?.localKey() }.toSet(),
        mergedBooks = decrypt(MERGES).orEmpty().split(',').mapNotNull { pair ->
            val old = pair.substringBefore(':').toLongOrNull() ?: return@mapNotNull null
            val target = pair.substringAfter(':').toLongOrNull() ?: return@mapNotNull null
            old to target
        }.toMap(),
        canDownload = decrypt(DOWNLOAD).toBoolean(),
        serverVersion = decrypt(VERSION),
        instanceId = decrypt(INSTANCE),
        userId = decrypt(USER)?.toLongOrNull(),
        cardRevisions = decrypt(REVISIONS).pairs(),
        verifiedAddressHash = decrypt(VERIFIED),
        changeMarks = decrypt(MARKS).orbitMarks(),
        finishThresholds = decrypt(THRESHOLDS).orEmpty().split(',').mapNotNull { pair ->
            pair.substringAfter('=').toDoubleOrNull()?.let { pair.substringBefore('=') to it }
        }.toMap(),
        progressEchoes = decrypt(ECHOES).pairs().mapValues { it.value.toLong() },
        librarySync = LibrarySyncState(
            ids = decrypt(LIBRARIES).orEmpty().split(',').filter(String::isNotBlank).toSet(),
            confirmed = decrypt(CONFIRMED).toBoolean(),
            lastSyncedAt = decrypt(LAST_SYNC)?.toLongOrNull(),
            seriesDefaults = decrypt(SERIES_DEFAULTS).seriesChoices(),
            seriesOverrides = decrypt(SERIES_OVERRIDES).seriesChoices(),
            comicLibraries = decrypt(COMIC_LIBRARIES).orEmpty().split(',').filter(String::isNotBlank).toSet(),
        ),
    ).let { saved ->
        val cached = index.read(saved)
        if (cached == null || saved.cardRevisions.isNotEmpty()) saved else saved.copy(cardRevisions = cached.revisions)
    }

    override suspend fun clear() {
        super.clear()
        kotlinx.coroutines.withContext(kotlinx.coroutines.Dispatchers.IO) { index.save(null) }
    }

    override fun extraFields(session: BookOrbitStoredSession) = mapOf(
        READ_ONLY to session.readOnlyKey.toString(),
        FEATURES to session.features.joinToString(",").ifEmpty { null },
        HELD to session.heldVersion,
        GONE to session.goneItems.joinToString(",") { it.substringAfterLast(':') }.ifEmpty { null },
        MERGES to session.mergedBooks.entries.joinToString(",") { "${it.key}:${it.value}" }.ifEmpty { null },
        DOWNLOAD to session.canDownload.toString(),
        VERSION to session.serverVersion,
        INSTANCE to session.instanceId,
        USER to session.userId?.toString(),
        VERIFIED to session.verifiedAddressHash,
        REVISIONS to index.legacyRevisions(session)?.encodePairs(),
        MARKS to session.changeMarks?.encode(),
        THRESHOLDS to session.finishThresholds.entries.joinToString(",") { "${it.key}=${it.value}" }.ifEmpty { null },
        ECHOES to session.progressEchoes.encodePairs(),
        // BookOrbit library IDs are namespaced integers.
        LIBRARIES to session.librarySync.ids.joinToString(",").ifEmpty { null },
        CONFIRMED to session.librarySync.confirmed.toString(),
        LAST_SYNC to session.librarySync.lastSyncedAt?.toString(),
        SERIES_DEFAULTS to session.librarySync.seriesDefaults.encodedChoices(),
        SERIES_OVERRIDES to session.librarySync.seriesOverrides.encodedChoices(),
        COMIC_LIBRARIES to session.librarySync.comicLibraries.joinToString(",").ifEmpty { null },
    )
}

private const val VERIFIED = "verified_address"
private const val READ_ONLY = "read_only_key"
private const val FEATURES = "features"
private const val GONE = "gone_uploads"
private const val HELD = "held_version"
private const val MERGES = "merged_books"
private const val DOWNLOAD = "can_download"
private const val VERSION = "server_version"
private const val USER = "user_id"
private const val THRESHOLDS = "finish_thresholds"
private const val MARKS = "change_marks"
private const val REVISIONS = "card_revisions"
private const val ECHOES = "position_echoes"
private const val INSTANCE = "instance_id"
private const val LIBRARIES = "sync_libraries"
private const val CONFIRMED = "libraries_confirmed"
private const val LAST_SYNC = "last_sync"
private const val SERIES_DEFAULTS = "series_defaults"
private const val SERIES_OVERRIDES = "series_overrides"
private const val COMIC_LIBRARIES = "comic_libraries"

private fun Map<String, Boolean>.encodedChoices() =
    entries.joinToString(",") { (id, value) -> "$id=$value" }.ifEmpty { null }

private fun String?.seriesChoices() = orEmpty().split(',').mapNotNull { entry ->
    entry.substringAfter('=').toBooleanStrictOrNull()?.let { entry.substringBefore('=') to it }
}.toMap()

private fun String?.pairs() = orEmpty().split(',').mapNotNull { pair ->
    pair.substringBefore(':').toLongOrNull()?.let { it to pair.substringAfter(':') }
}.toMap()

private fun Map<Long, *>.encodePairs() = entries.joinToString(",") { "${it.key}:${it.value}" }.ifEmpty { null }
