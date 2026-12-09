package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.stump.StumpUnauthorizedException
import javax.inject.Inject

class StumpRemoteSourceHealthCheck @Inject constructor(
    private val stumpApiFactory: StumpApiFactory,
    private val stumpCredentialStore: StumpCredentialStore,
) : RemoteSourceHealthCheck {
    override val sourceType: SourceType = SourceType.STUMP

    override suspend fun check(): RemoteSourceHealthCheckResult {
        val session = stumpCredentialStore.sessionFlow.value ?: return RemoteSourceHealthCheckResult.NotConfigured
        runWithStoredSessionAddressFailover(
            sessionStore = stumpCredentialStore,
            session = session,
            createApi = stumpApiFactory::create,
        ) { api, activeSession ->
            val refreshToken = activeSession.refreshToken?.takeIf(String::isNotBlank)
                ?: throw StumpUnauthorizedException()
            val refreshedSession = api.refreshSession(refreshToken)
            stumpCredentialStore.save(
                activeSession.copy(
                    accessToken = refreshedSession.accessToken,
                    refreshToken = refreshedSession.refreshToken,
                ),
            )
        }
        return RemoteSourceHealthCheckResult.Online
    }
}
