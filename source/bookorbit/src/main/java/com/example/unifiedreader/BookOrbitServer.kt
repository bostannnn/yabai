package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.core.model.sha256Hex
import com.example.unifiedreader.core.model.runSuspendCatching
import com.example.unifiedreader.data.bookorbit.BookOrbitApi
import com.example.unifiedreader.data.bookorbit.BookOrbitApiException
import com.example.unifiedreader.data.bookorbit.BookOrbitContract
import com.example.unifiedreader.data.bookorbit.BookOrbitServerInfo
import com.example.unifiedreader.data.bookorbit.BookOrbitUnauthorizedException
import com.example.unifiedreader.data.bookorbit.BookOrbitUser
import com.example.unifiedreader.data.bookorbit.BookOrbitVersion
import com.example.unifiedreader.data.bookorbit.createBookOrbitApi
import io.ktor.client.HttpClient
import io.ktor.http.HttpStatusCode
import javax.inject.Inject
import kotlinx.serialization.SerializationException

internal const val DOWNLOAD_PERMISSION =
    "To open books, enable “Download books” for this API key in BookOrbit, then sync again."
internal const val INCOMPLETE_SYNC = "BookOrbit sync was incomplete. Your previous library is unchanged. Try again."
private const val WRONG_SERVER = "This address doesn’t look like a BookOrbit server. Check the server address."
private const val MINIMUM = BookOrbitContract.OLDEST_TESTED_VERSION
private val minimumVersion = checkNotNull(BookOrbitVersion.parse(MINIMUM))

internal class BookOrbitMessage(val text: String) : IllegalStateException(text)

internal fun Throwable.bookOrbitMessage(fallback: String, connecting: Boolean): String = when {
    this is BookOrbitMessage -> text
    this is BookOrbitApiException && errorCode == "API_KEYS_DISABLED" ->
        "API keys are turned off on this BookOrbit server. Ask the administrator to enable them."
    this is BookOrbitApiException && missingPermission -> REFUSED_REQUEST
    this is BookOrbitUnauthorizedException ->
        "The BookOrbit API key is wrong or has expired. Enter a new key."
    this is SerializationException || this is BookOrbitApiException && statusCode == HttpStatusCode.NotFound.value ->
        if (connecting) WRONG_SERVER else INCOMPLETE_SYNC
    isRemoteServerAddressRetryableFailure() -> "BookOrbit didn’t answer. Check the address and your connection."
    else -> fallback
}

class BookOrbitServer @Inject constructor(
    private val httpClient: HttpClient,
    private val store: BookOrbitCredentialStore,
) : RemoteSourceHealthCheck {
    override val sourceType = SourceType.BOOKORBIT

    override suspend fun check(): RemoteSourceHealthCheckResult {
        val session = store.sessionFlow.value ?: return RemoteSourceHealthCheckResult.NotConfigured
        verifyAccess(session)
        return RemoteSourceHealthCheckResult.Online
    }

    internal suspend fun verifyAccess(session: BookOrbitStoredSession) = withInspection(session) { _, verified ->
        store.rememberAccess(session, verified)
    }

    internal suspend fun <T> withInspection(
        session: BookOrbitStoredSession, block: suspend (BookOrbitApi, BookOrbitStoredSession) -> T,
    ): T = runWithStoredSessionAddressFailover(store, session, { api(it, session) }) { api, active ->
        inspect(api, active) { verified -> block(api, verified) }
    }

    internal fun api(baseUrl: String, session: BookOrbitStoredSession): BookOrbitApi =
        createBookOrbitApi(httpClient, baseUrl, session.accessToken) {
            if (store.sessionFlow.value?.readOnlyKey == true) {
                store.updateIfCurrent(session) { it.copy(readOnlyKey = false) }
            }
        }

    internal suspend fun <T> withSession(session: BookOrbitStoredSession, block: suspend (BookOrbitApi) -> T): T =
        runWithStoredSessionAddressFailover(store, session, { api(it, session) }) { api, _ -> block(api) }

    /** Fetch identity before every catalog. Only a parsed version may appear in a message. */
    internal suspend fun <T> inspect(
        api: BookOrbitApi,
        session: BookOrbitStoredSession,
        light: Boolean = false,
        block: suspend (BookOrbitStoredSession) -> T,
    ): T {
        val address = (session.activeBaseUrl ?: session.baseUrl).sha256Hex()
        val cached = light && session.verifiedAddressHash == address
        val info = if (cached) session.info else api.catalog.getServerInfo()
        if (light) info.requireSameInstance(session)
        info.requireSupportedVersion()
        return runSuspendCatching {
            val user = api.catalog.getMe().requireKeySignIn()
            block(
                session.copy(
                    userId = user.id,
                    verifiedAddressHash = address,
                    instanceId = info.instanceId?.trim()?.takeIf(String::isNotEmpty),
                    serverVersion = info.version,
                    features = info.features,
                    canDownload = user.canDownload,
                ),
            )
        }.getOrElse { failure ->
            if (BookOrbitContract.shouldHoldQueue(failure, info)) {
                store.updateIfCurrent(session) { current ->
                    if (light && current.serverVersion != info.version) current
                    else current.copy(serverVersion = info.version, heldVersion = info.version)
                }
                throw BookOrbitMessage(info.updateMessage())
            }
            throw failure
        }
    }
}

private fun BookOrbitServerInfo.requireSameInstance(session: BookOrbitStoredSession) {
    if (instanceId?.trim()?.takeIf(String::isNotEmpty) != session.instanceId) {
        throw BookOrbitMessage("This is a different BookOrbit server. Check the address and sign in again.")
    }
}

private fun BookOrbitServerInfo.requireSupportedVersion() {
    val version = parsedVersion ?: throw BookOrbitMessage(WRONG_SERVER)
    if (version < minimumVersion) throw BookOrbitMessage("Update BookOrbit to $MINIMUM or later to connect.")
}

private fun BookOrbitUser.requireKeySignIn() = apply {
    if (id == null || authenticationMethod != "api_key") throw BookOrbitMessage(WRONG_SERVER)
}

internal fun BookOrbitServerInfo.updateMessage() =
    "BookOrbit $version sent an unexpected reply. Update yabai and sync again."
