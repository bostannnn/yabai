package com.example.unifiedreader

import com.example.unifiedreader.core.model.SourceType
import com.example.unifiedreader.data.kavita.KavitaUnauthorizedException
import com.example.unifiedreader.data.kavita.renewSession
import javax.inject.Inject

class KavitaRemoteSourceHealthCheck @Inject constructor(
    private val kavitaApiFactory: KavitaApiFactory,
    private val kavitaCredentialStore: KavitaCredentialStore,
) : RemoteSourceHealthCheck {
    override val sourceType: SourceType = SourceType.KAVITA

    override suspend fun check(): RemoteSourceHealthCheckResult {
        val session = kavitaCredentialStore.sessionFlow.value ?: return RemoteSourceHealthCheckResult.NotConfigured
        runWithStoredSessionAddressFailover(
            sessionStore = kavitaCredentialStore,
            session = session,
            createApi = kavitaApiFactory::create,
        ) { api, activeSession ->
            try {
                api.getLibraries(activeSession.accessToken)
            } catch (_: KavitaUnauthorizedException) {
                kavitaCredentialStore.saveRenewedTokens(
                    renewed = api.renewSession(
                        accessToken = activeSession.accessToken,
                        refreshToken = activeSession.refreshToken,
                        apiKey = activeSession.apiKey,
                    ),
                    runSession = activeSession,
                )
            }
        }
        return RemoteSourceHealthCheckResult.Online
    }
}
